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

   --  A window's tabs, in order, with the shown one.
   function Tabs_Of (Runtime : Runtime_Window) return Files.Session.Saved_Tabs is
      Saved : Files.Session.Saved_Tabs;
   begin
      if Runtime.Tabs.Is_Empty then
         Saved.Paths.Append (To_Unbounded_String (Files.Model.Current_Path (Runtime.Model)));
      else
         for Index in Runtime.Tabs.First_Index .. Runtime.Tabs.Last_Index loop
            Saved.Paths.Append
              (To_Unbounded_String
                 (Files.Model.Current_Path
                    (if Index = Runtime.Active_Tab then Runtime.Model else Runtime.Tabs (Index))));
         end loop;
         Saved.Active := Runtime.Active_Tab;
      end if;
      return Saved;
   end Tabs_Of;
begin
   for Runtime of Runtime_Windows loop
      if Is_Browser (Runtime) then
         if Closing_Only and then not Runtime.Closing then
            --  A browser window stays open: its end writes the session.
            return;
         end if;
         Windows.Append (Tabs_Of (Runtime));
         if Length (Settings_Path) = 0 then
            Settings_Path := Runtime.Settings_Path;
         end if;
      end if;
   end loop;
   if not Windows.Is_Empty then
      Files.Session.Save (To_String (Settings_Path), Windows);
   end if;
end Save_Session;
