with Files.Model.Quick_Look;
with Files.Model.Settings_Pane;
with Files.Session;

--  The windows and tabs kept for the next start: written when no browser
--  window would be left open, with every browser window going then (all of
--  them when files ends; with Closing_Only, those closing this pass, and
--  only when none stays open). A window closed while others stay is not
--  kept: files opens with those still open when it ends.
separate (Files.Application.Windows)
procedure Save_Session (Runtime_Windows : Runtime_Window_Vectors.Vector; Closing_Only : Boolean) is
   Windows       : Files.Session.Window_Vectors.Vector;
   Settings_Path : Unbounded_String;

   function Is_Browser (Runtime : Runtime_Window) return Boolean is
     (Runtime.Handle /= null
      and then not Files.Model.Settings_Pane.Is_Window (Runtime.Model)
      and then not Files.Model.Quick_Look.Is_Window (Runtime.Model));

   --  A pane's tabs, in order, with the shown one: Model is the shown
   --  tab's, Tabs every tab's when there are two or more.
   function Pane_Of
     (Model : Files.Model.Window_Model; Tabs : Model_Vectors.Vector; Active : Positive)
      return Files.Session.Saved_Tabs
   is
      Saved : Files.Session.Saved_Tabs;
   begin
      if Tabs.Is_Empty then
         Saved.Paths.Append (To_Unbounded_String (Files.Model.Current_Path (Model)));
      else
         for Index in Tabs.First_Index .. Tabs.Last_Index loop
            Saved.Paths.Append
              (To_Unbounded_String (Files.Model.Current_Path (if Index = Active then Model else Tabs (Index))));
         end loop;
         Saved.Active := Active;
      end if;
      return Saved;
   end Pane_Of;

   --  A window's tabs; split, the left pane's and the right's, and which was in use.
   function Tabs_Of (Runtime : Runtime_Window) return Files.Session.Saved_Tabs is
      Shown : constant Files.Session.Saved_Tabs := Pane_Of (Runtime.Model, Runtime.Tabs, Runtime.Active_Tab);
   begin
      if not Runtime.Split then
         return Shown;
      end if;
      declare
         Other : constant Files.Session.Saved_Tabs :=
           Pane_Of (Runtime.Other.Model, Runtime.Other.Tabs, Runtime.Other.Active_Tab);
         Left  : constant Files.Session.Saved_Tabs := (if Runtime.Right_Active then Other else Shown);
         Right : constant Files.Session.Saved_Tabs := (if Runtime.Right_Active then Shown else Other);
      begin
         return
           (Paths        => Left.Paths, Active => Left.Active, Pane_Paths => Right.Paths,
            Pane_Active  => Right.Active, Pane_Focused => Runtime.Right_Active, Closed => <>);
      end;
   end Tabs_Of;
begin
   for Runtime of Runtime_Windows loop
      if Is_Browser (Runtime) then
         if Closing_Only and then not Runtime.Closing then
            --  A browser window stays open: its end writes the session.
            return;
         end if;
         declare
            Saved : Files.Session.Saved_Tabs := Tabs_Of (Runtime);
         begin
            for Tab of Runtime.Closed_Tabs loop
               Saved.Closed.Append (Files.Session.Closed_Folder'(Path => Tab.Kept.Path, Place => Tab.At_Place));
            end loop;
            Windows.Append (Saved);
         end;
         if Length (Settings_Path) = 0 then
            Settings_Path := Runtime.Settings_Path;
         end if;
      end if;
   end loop;
   if not Windows.Is_Empty then
      Files.Session.Save (To_String (Settings_Path), Windows);
   end if;
end Save_Session;
