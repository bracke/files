with Glfw.Windows.Focusing;

with Files.Controller;
with Files.Model.Quick_Look;
with Files.Model.Settings_Pane;
with Files.Model.Tabs;

--  New windows and tabs. A browser window's command asks (Files.Model.Tabs)
--  and this carries it out on the next pass of the event loop. A new window
--  shows its folder in a window of its own, the size of the one that asked;
--  a tab's model is kept beside its window (Runtime_Window.Tabs) and the
--  shown one swapped in as the window's model, so all else works on one
--  model as before. A tab shown again takes in the settings changed while
--  it was hidden, as another window does. Closing the last tab closes the
--  window. Each pass also tells every tabbed window's model its tabs'
--  names, for the tab bar.
separate (Files.Application.Windows.Host_Settings_Window)
procedure Host_Tabs (Runtime_Windows : in out Runtime_Window_Vectors.Vector) is
   use type Files.Model.Tabs.Request_Kind;

   function Is_Browser (Model : Files.Model.Window_Model) return Boolean is
     (not Files.Model.Settings_Pane.Is_Window (Model) and then not Files.Model.Quick_Look.Is_Window (Model));

   function Tab_Count (Runtime : Runtime_Window) return Positive is
     (Positive'Max (1, Natural (Runtime.Tabs.Length)));

   --  Show the Index-th tab: the shown model put back in its place, the
   --  Index-th taken out, and what the window drew or held for the old
   --  folder dropped.
   procedure Show_Tab (Runtime : in out Runtime_Window; Index : Positive) is
   begin
      if Index = Runtime.Active_Tab then
         return;
      end if;
      Runtime.Tabs (Runtime.Active_Tab) := Runtime.Model;
      Runtime.Tab_Settings (Runtime.Active_Tab) := Runtime.Settings;
      Runtime.Model := Runtime.Tabs (Index);
      Runtime.Active_Tab := Index;
      declare
         Seen : Files.Settings.Settings_Model := Runtime.Tab_Settings (Index);
      begin
         Files.Controller.Adopt_Shared_Settings (Runtime.Model, Seen, Runtime.Settings);
      end;
      Runtime.Synced_Settings_Revision := Files.Model.Settings_Revision (Runtime.Model);
      Runtime.Frame_Cache_Valid := False;
      Runtime.Shown_Frame_Valid := False;
      Runtime.Palette_Overlay_Built := False;
      Runtime.Settings_Overlay_Built := False;
      Runtime.Drag_Source_Index := 0;
      Runtime.Drag_Source_Rows := 0;
      Runtime.Drag_Source_Path := Ada.Strings.Unbounded.Null_Unbounded_String;
      Runtime.Scrollbar_Drag_Target := Files.Input_Actions.No_Scroll_Target;
      Runtime.Column_Resize.Active := False;
      Runtime.Rename_Select_Item := 0;
      Runtime.Rename_Click_Item := 0;
      Runtime.Last_Click_Item := 0;
      Runtime.Last_Click_Path := Ada.Strings.Unbounded.Null_Unbounded_String;
      Runtime.Deferred_Click_Pending := False;
   end Show_Tab;

   --  A tab after the shown one, showing Path, made the shown one.
   procedure Add_Tab (Runtime : in out Runtime_Window; Path : String) is
      Window : Files.Application.Startup_Window;
      Opened : Boolean;
   begin
      Files.Application.Open_Folder_Window (Window, Runtime.Settings, Path, Opened);
      if not Opened then
         return;
      end if;
      Files.Controller.Open_Window (Window.Model);
      if Runtime.Tabs.Is_Empty then
         Runtime.Tabs.Append (Runtime.Model);
         Runtime.Tab_Settings.Append (Runtime.Settings);
         Runtime.Active_Tab := 1;
      end if;
      Runtime.Tabs.Insert (Runtime.Active_Tab + 1, Window.Model);
      Runtime.Tab_Settings.Insert (Runtime.Active_Tab + 1, Runtime.Settings);
      Show_Tab (Runtime, Runtime.Active_Tab + 1);
   end Add_Tab;

   --  Close the Index-th tab, or the window when it is the last.
   procedure Close_Tab (Runtime : in out Runtime_Window; Index : Positive) is
   begin
      if Tab_Count (Runtime) <= 1 then
         Glfw.Windows.Set_Should_Close (As_Window (Runtime.Handle), True);
         return;
      end if;
      if Index not in Runtime.Tabs.First_Index .. Runtime.Tabs.Last_Index then
         return;
      end if;
      if Index = Runtime.Active_Tab then
         --  Another tab shown first, so the closing one is in its place.
         Show_Tab (Runtime, (if Index < Runtime.Tabs.Last_Index then Index + 1 else Index - 1));
      end if;
      Files.Controller.End_Window
        (Runtime.Tabs (Index), Runtime.Settings, To_String (Runtime.Settings_Path), Width => 0, Height => 0);
      Runtime.Tabs.Delete (Index);
      Runtime.Tab_Settings.Delete (Index);
      if Index < Runtime.Active_Tab then
         Runtime.Active_Tab := Runtime.Active_Tab - 1;
      end if;
      if Natural (Runtime.Tabs.Length) = 1 then
         --  One tab left: the window's own model, and no bar.
         Runtime.Tabs.Clear;
         Runtime.Tab_Settings.Clear;
         Runtime.Active_Tab := 1;
      end if;
   end Close_Tab;

   --  Tell the model the tabs' names, for the tab bar.
   procedure Name_Tabs (Runtime : in out Runtime_Window) is
      Names : Files.Types.String_Vectors.Vector;
   begin
      for Index in Runtime.Tabs.First_Index .. Runtime.Tabs.Last_Index loop
         Names.Append
           (To_Unbounded_String
              (Files.Model.Tabs.Name_For
                 (Files.Model.Current_Path
                    (if Index = Runtime.Active_Tab then Runtime.Model else Runtime.Tabs (Index)))));
      end loop;
      Files.Controller.Show_Tabs (Runtime.Model, Names, Runtime.Active_Tab);
   end Name_Tabs;

   --  New windows asked for, opened once the windows are no longer walked.
   type New_Window is record
      Path   : Ada.Strings.Unbounded.Unbounded_String;
      Asker  : Positive;
   end record;
   package New_Window_Vectors is new Ada.Containers.Vectors (Positive, New_Window);
   Wanted : New_Window_Vectors.Vector;
begin
   for Index in Runtime_Windows.First_Index .. Runtime_Windows.Last_Index loop
      if Is_Live (Runtime_Windows (Index)) and then Is_Browser (Runtime_Windows (Index).Model) then
         declare
            Runtime : Runtime_Window renames Runtime_Windows (Index);
            Asked   : constant Files.Model.Tabs.Request := Files.Controller.Take_Tab_Request (Runtime.Model);
            Count   : constant Positive := Tab_Count (Runtime);
         begin
            case Asked.Kind is
               when Files.Model.Tabs.No_Request =>
                  null;
               when Files.Model.Tabs.New_Window =>
                  Wanted.Append (New_Window'(Path => Asked.Path, Asker => Index));
               when Files.Model.Tabs.New_Tab =>
                  Add_Tab (Runtime, To_String (Asked.Path));
               when Files.Model.Tabs.Close_Tab =>
                  Close_Tab (Runtime, Runtime.Active_Tab);
               when Files.Model.Tabs.Close_Tab_At =>
                  Close_Tab (Runtime, Asked.Tab);
               when Files.Model.Tabs.Next_Tab =>
                  if Count > 1 then
                     Show_Tab (Runtime, (if Runtime.Active_Tab < Count then Runtime.Active_Tab + 1 else 1));
                  end if;
               when Files.Model.Tabs.Previous_Tab =>
                  if Count > 1 then
                     Show_Tab (Runtime, (if Runtime.Active_Tab > 1 then Runtime.Active_Tab - 1 else Count));
                  end if;
               when Files.Model.Tabs.Select_Tab =>
                  if Asked.Tab in 1 .. Count then
                     Show_Tab (Runtime, Asked.Tab);
                  end if;
            end case;
            if not Runtime.Tabs.Is_Empty or else Asked.Kind /= Files.Model.Tabs.No_Request then
               Name_Tabs (Runtime);
            end if;
         end;
      end if;
   end loop;

   for Each of Wanted loop
      declare
         --  Copies: a reference into the windows held across the append
         --  would tamper with them.
         Settings : constant Files.Settings.Settings_Model := Runtime_Windows (Each.Asker).Settings;
         Stored   : constant Unbounded_String := Runtime_Windows (Each.Asker).Settings_Path;
         Window_W : Glfw.Size := 0;
         Window_H : Glfw.Size := 0;
         Window   : Files.Application.Startup_Window;
         Opened   : Boolean;
      begin
         Glfw.Windows.Get_Size (As_Window (Runtime_Windows (Each.Asker).Handle), Window_W, Window_H);
         Files.Application.Open_Folder_Window (Window, Settings, To_String (Each.Path), Opened);
         if Opened then
            Append_Runtime_Window
              (Runtime_Windows => Runtime_Windows,
               Startup_Window  => Window,
               Settings        => Settings,
               Settings_Path   => Stored,
               Width           =>
                 (if Window_W > 0 then Natural (Window_W) else Files.Rendering.Layouts.Default_Window_Width),
               Height          =>
                 (if Window_H > 0 then Natural (Window_H) else Files.Rendering.Layouts.Default_Window_Height));
            Glfw.Windows.Focusing.Request (As_Window (Runtime_Windows (Runtime_Windows.Last_Index).Handle));
         end if;
      end;
   end loop;
end Host_Tabs;
