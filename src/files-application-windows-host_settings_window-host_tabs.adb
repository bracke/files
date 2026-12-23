with Hostkit.App_Tasks;
with Glfw.Windows.Focusing;

with Files.Controller;
with Files.Model.Quick_Look;
with Files.Model.Settings_Pane;
with Files.Model.Tabs;
with Files.Rendering.Layouts.Tabs;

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

   --  The folder the Index-th tab shows.
   function Tab_Path (Runtime : Runtime_Window; Index : Positive) return String is
     (Files.Model.Current_Path (if Index = Runtime.Active_Tab then Runtime.Model else Runtime.Tabs (Index)));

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
      --  Another model: its revision counters may read as the last one's did,
      --  so the snapshot is built again whatever they say.
      Runtime.View.Snapshot_Valid := False;
      Forget_Shown_State (Runtime);
   end Show_Tab;

   --  A tab showing Path, made the shown one: after the one shown now, or
   --  the At_Place-th (the last, when there are fewer).
   procedure Add_Tab (Runtime : in out Runtime_Window; Path : String; At_Place : Natural := 0) is
      Place  : Positive;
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
      Place :=
        (if At_Place = 0 then Runtime.Active_Tab + 1
         else Positive'Min (At_Place, Natural (Runtime.Tabs.Length) + 1));
      Runtime.Tabs.Insert (Place, Window.Model);
      Runtime.Tab_Settings.Insert (Place, Runtime.Settings);
      if Place <= Runtime.Active_Tab then
         Runtime.Active_Tab := Runtime.Active_Tab + 1;
      end if;
      Show_Tab (Runtime, Place);
   end Add_Tab;

   --  Open the tab closed last again, where it was: its folder, not what was
   --  selected in it. One whose folder is gone is passed over for the one
   --  closed before it.
   procedure Reopen_Tab (Runtime : in out Runtime_Window) is
      Before : constant Positive := Tab_Count (Runtime);
   begin
      while not Runtime.Closed_Tabs.Is_Empty and then Tab_Count (Runtime) = Before loop
         declare
            Last : constant Closed_Tab := Runtime.Closed_Tabs.Last_Element;
         begin
            Runtime.Closed_Tabs.Delete_Last;
            Add_Tab (Runtime, To_String (Last.Path), Last.At_Place);
         end;
      end loop;
   end Reopen_Tab;

   --  Note the Index-th tab as closed, for Reopen_Tab.
   procedure Note_Closed (Runtime : in out Runtime_Window; Index : Positive) is
   begin
      if Natural (Runtime.Closed_Tabs.Length) >= Max_Closed_Tabs then
         Runtime.Closed_Tabs.Delete_First;
      end if;
      Runtime.Closed_Tabs.Append
        (Closed_Tab'(Path => To_Unbounded_String (Tab_Path (Runtime, Index)), At_Place => Index));
   end Note_Closed;

   --  Take the Index-th of two tabs or more out of the window, another shown
   --  first when it is the shown one; Seen is the settings it last took in.
   procedure Remove_Tab
     (Runtime : in out Runtime_Window;
      Index   : Positive;
      Removed : out Files.Model.Window_Model;
      Seen    : out Files.Settings.Settings_Model) is
   begin
      if Index = Runtime.Active_Tab then
         --  Another tab shown first, so the leaving one is in its place.
         Show_Tab (Runtime, (if Index < Runtime.Tabs.Last_Index then Index + 1 else Index - 1));
      end if;
      Removed := Runtime.Tabs (Index);
      Seen := Runtime.Tab_Settings (Index);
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
   end Remove_Tab;

   --  Close the Index-th tab, or the window when it is the last.
   procedure Close_Tab (Runtime : in out Runtime_Window; Index : Positive) is
      Removed : Files.Model.Window_Model;
      Seen    : Files.Settings.Settings_Model;
   begin
      if Tab_Count (Runtime) <= 1 then
         if Runtime.Split then
            --  The pane's last tab closes the pane, not the window.
            Note_Closed (Runtime, 1);
            Panes.Switch (Runtime);
            Panes.Toggle (Runtime);
         else
            Glfw.Windows.Set_Should_Close (As_Window (Runtime.Handle), True);
         end if;
         return;
      end if;
      if Index not in Runtime.Tabs.First_Index .. Runtime.Tabs.Last_Index then
         return;
      end if;
      Note_Closed (Runtime, Index);
      Remove_Tab (Runtime, Index, Removed, Seen);
      Files.Controller.End_Window
        (Removed, Runtime.Settings, To_String (Runtime.Settings_Path), Width => 0, Height => 0);
   end Close_Tab;

   --  Move the From-th tab to be the To-th; the shown one stays shown.
   procedure Move_Tab (Runtime : in out Runtime_Window; From, To : Positive) is
      Count : constant Positive := Tab_Count (Runtime);
   begin
      if Count < 2 or else From = To or else From > Count or else To > Count then
         return;
      end if;
      --  The shown model in its place first: the slot moves with it.
      Runtime.Tabs (Runtime.Active_Tab) := Runtime.Model;
      Runtime.Tab_Settings (Runtime.Active_Tab) := Runtime.Settings;
      declare
         Moved_Model    : constant Files.Model.Window_Model := Runtime.Tabs (From);
         Moved_Settings : constant Files.Settings.Settings_Model := Runtime.Tab_Settings (From);
      begin
         Runtime.Tabs.Delete (From);
         Runtime.Tab_Settings.Delete (From);
         Runtime.Tabs.Insert (To, Moved_Model);
         Runtime.Tab_Settings.Insert (To, Moved_Settings);
      end;
      if Runtime.Active_Tab = From then
         Runtime.Active_Tab := To;
      elsif From < Runtime.Active_Tab and then To >= Runtime.Active_Tab then
         Runtime.Active_Tab := Runtime.Active_Tab - 1;
      elsif From > Runtime.Active_Tab and then To <= Runtime.Active_Tab then
         Runtime.Active_Tab := Runtime.Active_Tab + 1;
      end if;
   end Move_Tab;

   --  Close every tab but the shown one, or those after it.
   procedure Close_Others (Runtime : in out Runtime_Window; After_Only : Boolean) is
   begin
      for Index in reverse 1 .. Tab_Count (Runtime) loop
         exit when Tab_Count (Runtime) <= 1;
         if Index > Runtime.Active_Tab or else (not After_Only and then Index < Runtime.Active_Tab) then
            Close_Tab (Runtime, Index);
         end if;
      end loop;
   end Close_Others;

   --  The tabs kept from the last session (Files.Session): opened after the
   --  window's first, and the one shown then shown again; a window split
   --  then is split again, with the right pane's tabs, and the pane in use
   --  then in use again.
   procedure Restore_Tabs (Runtime : in out Runtime_Window) is
      Paths   : constant Files.Types.String_Vectors.Vector := Runtime.Restore_Tabs;
      Pane    : constant Files.Types.String_Vectors.Vector := Runtime.Restore_Pane;
      Focused : constant Boolean := Runtime.Restore_Pane_Focused;

      --  Open the tabs after the shown pane's first, and show the Wanted one of all.
      procedure Open_Tabs (After_First : Files.Types.String_Vectors.Vector; Wanted : Natural) is
         Shown : Positive := 1;
      begin
         for Index in After_First.First_Index .. After_First.Last_Index loop
            declare
               Before : constant Positive := Tab_Count (Runtime);
            begin
               Add_Tab (Runtime, To_String (After_First (Index)));
               --  The pane's own folder is the first tab: these follow it.
               if Tab_Count (Runtime) > Before and then Index + 1 = Wanted then
                  Shown := Tab_Count (Runtime);
               end if;
            end;
         end loop;
         if Tab_Count (Runtime) > 1 then
            Show_Tab (Runtime, Shown);
         end if;
      end Open_Tabs;

      Wanted      : constant Natural := Runtime.Restore_Active;
      Pane_Wanted : constant Positive := Runtime.Restore_Pane_Active;
   begin
      Runtime.Restore_Tabs.Clear;
      Runtime.Restore_Active := 0;
      Runtime.Restore_Pane.Clear;
      Runtime.Restore_Pane_Active := 1;
      Runtime.Restore_Pane_Focused := False;
      Open_Tabs (Paths, Wanted);
      if not Pane.Is_Empty and then not Runtime.Split then
         Panes.Toggle (Runtime, At_Path => To_String (Pane.First_Element));
         if Runtime.Split then
            Panes.Switch (Runtime);
            declare
               Rest : Files.Types.String_Vectors.Vector := Pane;
            begin
               Rest.Delete_First;
               Open_Tabs (Rest, Pane_Wanted);
            end;
            if not Focused then
               Panes.Switch (Runtime);
            end if;
         end if;
      end if;
   end Restore_Tabs;

   --  Tell the model the tabs' folders and which the bar shows, for the bar.
   procedure Name_Tabs (Runtime : in out Runtime_Window) is
      Paths : Files.Types.String_Vectors.Vector;
      Bar   : Tab_Scroll renames Runtime.Tab_Bar;
      Strip : constant Files.Rendering.Layouts.Tabs.Tab_Strip :=
        Files.Rendering.Layouts.Tabs.Strip_Of
          (Natural (Geometry_Of (Runtime).Frame_W), Files.Rendering.Cell_Height_For (Runtime.Font_Pixel_Size),
           Tab_Count (Runtime), Bar.First);
   begin
      for Index in Runtime.Tabs.First_Index .. Runtime.Tabs.Last_Index loop
         Paths.Append (To_Unbounded_String (Tab_Path (Runtime, Index)));
      end loop;
      Bar :=
        (First  =>
           (if Bar.Active = Runtime.Active_Tab and then Bar.Count = Strip.Count and then Bar.Shown = Strip.Shown
            then Strip.First
            else Files.Rendering.Layouts.Tabs.First_Showing (Strip, Runtime.Active_Tab)),
         Active => Runtime.Active_Tab,
         Count  => Strip.Count,
         Shown  => Strip.Shown);
      Files.Controller.Show_Tabs (Runtime.Model, Paths, Runtime.Active_Tab, Bar.First,
         Can_Reopen => not Runtime.Closed_Tabs.Is_Empty);
   end Name_Tabs;

   --  New windows asked for, opened once the windows are no longer walked.
   --  A tab moved into a window of its own brings its model: its
   --  selection, history and work go with it.
   type New_Window is record
      Path   : Ada.Strings.Unbounded.Unbounded_String;
      Asker  : Positive;
      Moved  : Boolean := False;
      Model  : Files.Model.Window_Model;
   end record;
   package New_Window_Vectors is new Ada.Containers.Vectors (Positive, New_Window);
   Wanted : New_Window_Vectors.Vector;
begin
   --  A task chosen from the Dock's menu (macOS; elsewhere it starts a
   --  process of its own): New Window on the home folder, a place on
   --  itself, sized as the first window.
   declare
      Chosen : Hostkit.App_Tasks.App_Task;
      Found  : Boolean;
   begin
      Hostkit.App_Tasks.Take_Chosen (Found, Chosen);
      if Found and then not Chosen.Arguments.Is_Empty then
         for Index in Runtime_Windows.First_Index .. Runtime_Windows.Last_Index loop
            if Is_Live (Runtime_Windows (Index)) and then Is_Browser (Runtime_Windows (Index).Model) then
               Wanted.Append
                 (New_Window'(Path   =>
                                (if To_String (Chosen.Arguments.Last_Element) = "--new-window"
                                 then To_Unbounded_String (Files.Application.Home_Directory)
                                 else Chosen.Arguments.Last_Element),
                              Asker  => Index,
                              others => <>));
               exit;
            end if;
         end loop;
      end if;
   end;
   for Index in Runtime_Windows.First_Index .. Runtime_Windows.Last_Index loop
      if Is_Live (Runtime_Windows (Index)) and then Is_Browser (Runtime_Windows (Index).Model) then
         declare
            Runtime : Runtime_Window renames Runtime_Windows (Index);
            Restore : constant Boolean :=
              not Runtime.Restore_Tabs.Is_Empty or else not Runtime.Restore_Pane.Is_Empty;
            Asked   : constant Files.Model.Tabs.Request := Files.Controller.Take_Tab_Request (Runtime.Model);
            Count   : constant Positive := Tab_Count (Runtime);
         begin
            if Restore then
               Restore_Tabs (Runtime);
            end if;
            case Asked.Kind is
               when Files.Model.Tabs.No_Request =>
                  null;
               when Files.Model.Tabs.New_Window =>
                  Wanted.Append (New_Window'(Path => Asked.Path, Asker => Index, others => <>));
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
               when Files.Model.Tabs.Move_Tab =>
                  if Asked.Tab in 1 .. Count and then Asked.To in 1 .. Count then
                     Move_Tab (Runtime, Asked.Tab, Asked.To);
                  end if;
               when Files.Model.Tabs.Detach_Tab =>
                  declare
                     Tab : constant Natural := (if Asked.Tab = 0 then Runtime.Active_Tab else Asked.Tab);
                  begin
                     --  The last tab is the window already.
                     if Count > 1 and then Tab in 1 .. Count then
                        declare
                           Leaving : New_Window :=
                             (Path => To_Unbounded_String (Tab_Path (Runtime, Tab)), Asker => Index, Moved => True,
                              Model => <>);
                           Seen    : Files.Settings.Settings_Model;
                        begin
                           Remove_Tab (Runtime, Tab, Leaving.Model, Seen);
                           --  What changed while it was hidden, as a tab shown again takes it.
                           Files.Controller.Adopt_Shared_Settings (Leaving.Model, Seen, Runtime.Settings);
                           Wanted.Append (Leaving);
                        end;
                     end if;
                  end;
               when Files.Model.Tabs.Close_Other_Tabs =>
                  Close_Others (Runtime, After_Only => False);
               when Files.Model.Tabs.Close_Tabs_Right =>
                  Close_Others (Runtime, After_Only => True);
               when Files.Model.Tabs.Reopen_Tab =>
                  Reopen_Tab (Runtime);
               when Files.Model.Tabs.Toggle_Split =>
                  Panes.Toggle (Runtime);
               when Files.Model.Tabs.Switch_Pane =>
                  Panes.Switch (Runtime);
               when Files.Model.Tabs.Tab_Menu =>
                  if Asked.Tab in 1 .. Count then
                     Show_Tab (Runtime, Asked.Tab);
                     Files.Controller.Open_Tab_Menu (Runtime.Model, Asked.X, Asked.Y);
                  end if;
            end case;
            if Restore or else not Runtime.Tabs.Is_Empty or else Asked.Kind /= Files.Model.Tabs.No_Request
              or else Files.Model.Can_Reopen_Tab (Runtime.Model) = Runtime.Closed_Tabs.Is_Empty
            then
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
         if Each.Moved then
            Window.Model := Each.Model;
            Window.Path := Each.Path;
            Window.Title := Each.Path;
            Opened := True;
         else
            Files.Application.Open_Folder_Window (Window, Settings, To_String (Each.Path), Opened);
         end if;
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
