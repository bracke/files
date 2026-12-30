with Files.Application.Homepage;
with Guikit.Error_Log;
with Hostkit.App_Tasks;
with Glfw.Windows.Focusing;

with Files.Controller;
with Files.IO.Fs_Primitives;
with Files.Model.Context_Menu;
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
   use type Files.UI_Types.Context_Menu_Target;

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
      Files.Controller.Carry_Full_Screen (From => Runtime.Tabs (Runtime.Active_Tab), To => Runtime.Model);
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

   --  Model as a tab, made the shown one: the At_Place-th, or the last when
   --  there are fewer. Seen is the settings it last took in.
   procedure Put_Tab
     (Runtime  : in out Runtime_Window;
      Model    : Files.Model.Window_Model;
      Seen     : Files.Settings.Settings_Model;
      At_Place : Positive)
   is
      Place : Positive;
   begin
      if Runtime.Tabs.Is_Empty then
         Runtime.Tabs.Append (Runtime.Model);
         Runtime.Tab_Settings.Append (Runtime.Settings);
         Runtime.Active_Tab := 1;
      end if;
      Place := Positive'Min (At_Place, Natural (Runtime.Tabs.Length) + 1);
      Runtime.Tabs.Insert (Place, Model);
      Runtime.Tab_Settings.Insert (Place, Seen);
      if Place <= Runtime.Active_Tab then
         Runtime.Active_Tab := Runtime.Active_Tab + 1;
      end if;
      Show_Tab (Runtime, Place);
   end Put_Tab;

   --  A tab showing Path, made the shown one: after the one shown now, or
   --  the At_Place-th (the last, when there are fewer).
   procedure Add_Tab (Runtime : in out Runtime_Window; Path : String; At_Place : Natural := 0) is
      Window : Files.Application.Startup_Window;
      Opened : Boolean;
   begin
      Files.Application.Open_Folder_Window (Window, Runtime.Settings, Path, Opened);
      if not Opened then
         return;
      end if;
      Files.Controller.Open_Window (Window.Model);
      Put_Tab (Runtime, Window.Model, Runtime.Settings, (if At_Place = 0 then Runtime.Active_Tab + 1 else At_Place));
   end Add_Tab;

   --  Open the tab closed last again, where it was: with what was
   --  selected in it, how far it was scrolled and where Back and Forward go.
   --  One whose folder is gone is passed over for the one closed before it.
   procedure Reopen_Tab (Runtime : in out Runtime_Window) is
      Before : constant Positive := Tab_Count (Runtime);
   begin
      while not Runtime.Closed_Tabs.Is_Empty and then Tab_Count (Runtime) = Before loop
         declare
            Last : constant Closed_Tab := Runtime.Closed_Tabs.Last_Element;
         begin
            Runtime.Closed_Tabs.Delete_Last;
            Add_Tab (Runtime, To_String (Last.Kept.Path), Last.At_Place);
            if Tab_Count (Runtime) > Before then
               Files.Controller.Bring_Back_Tab (Runtime.Model, Last.Kept);
            end if;
         end;
      end loop;
   end Reopen_Tab;

   --  Whether Reopen_Tab would find a closed tab whose folder is there.
   function Any_Closed_There (Runtime : Runtime_Window) return Boolean is
     (for some Tab of reverse Runtime.Closed_Tabs =>
        Files.IO.Fs_Primitives.Directory_Exists (To_String (Tab.Kept.Path)));

   --  Note the Index-th tab as closed, for Reopen_Tab.
   procedure Note_Closed (Runtime : in out Runtime_Window; Index : Positive) is
   begin
      if Natural (Runtime.Closed_Tabs.Length) >= Max_Closed_Tabs then
         Runtime.Closed_Tabs.Delete_First;
      end if;
      Runtime.Closed_Tabs.Append
        (Closed_Tab'
           (Kept     =>
              Files.Model.Tabs.Keep (if Index = Runtime.Active_Tab then Runtime.Model else Runtime.Tabs (Index)),
            At_Place => Index));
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
         --  One tab left: the window's own model.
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
      Left    : constant Files.Model.Tabs.Kept_Vectors.Vector := Runtime.Restore_Tabs;
      Pane    : constant Files.Model.Tabs.Kept_Vectors.Vector := Runtime.Restore_Pane;
      Focused : constant Boolean := Runtime.Restore_Pane_Focused;

      --  Open the tabs after the first, which the pane shows, each with what
      --  was kept of it, and show the Wanted one.
      procedure Open_Tabs (Tabs : Files.Model.Tabs.Kept_Vectors.Vector; Wanted : Natural) is
         Shown : Positive := 1;
      begin
         for Index in Tabs.First_Index .. Tabs.Last_Index loop
            declare
               Before : constant Positive := Tab_Count (Runtime);
            begin
               if Index > Tabs.First_Index then
                  Add_Tab (Runtime, To_String (Tabs (Index).Path));
               end if;
               if Index = Tabs.First_Index or else Tab_Count (Runtime) > Before then
                  Files.Controller.Bring_Back_Tab (Runtime.Model, Tabs (Index));
                  if Index = Wanted then
                     Shown := Tab_Count (Runtime);
                  end if;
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
      Open_Tabs (Left, Wanted);
      if not Pane.Is_Empty and then not Runtime.Split then
         Panes.Toggle (Runtime, At_Path => To_String (Pane.First_Element.Path));
         if Runtime.Split then
            Panes.Switch (Runtime);
            Open_Tabs (Pane, Pane_Wanted);
            if not Focused then
               Panes.Switch (Runtime);
            end if;
         end if;
      end if;
   end Restore_Tabs;

   --  Tell a pane's model its tabs' folders and which the bar shows, for the
   --  bar: Tabs is empty with one tab, and the shown one's place in it stale.
   procedure Name_Pane
     (Runtime : Runtime_Window;
      Model   : in out Files.Model.Window_Model;
      Tabs    : Model_Vectors.Vector;
      Active  : Positive;
      Bar     : in out Tab_Scroll;
      Width   : Natural)
   is
      Paths : Files.Types.String_Vectors.Vector;
      Names : Files.Types.String_Vectors.Vector;
      Strip : Files.Rendering.Layouts.Tabs.Tab_Strip;
   begin
      if Tabs.Is_Empty then
         Paths.Append (To_Unbounded_String (Files.Model.Current_Path (Model)));
      end if;
      for Index in Tabs.First_Index .. Tabs.Last_Index loop
         Paths.Append
           (To_Unbounded_String (Files.Model.Current_Path (if Index = Active then Model else Tabs (Index))));
      end loop;
      for Path of Paths loop
         Names.Append (To_Unbounded_String (Files.Model.Tabs.Name_For (To_String (Path))));
      end loop;
      Strip :=
        Files.Rendering.Layouts.Tabs.Strip_Of
          (Width, Files.Rendering.Cell_Height_For (Runtime.Font_Pixel_Size), Names, Bar.First);
      Bar :=
        (First  =>
           (if Bar.Active = Active and then Bar.Count = Strip.Count and then Bar.Shown = Strip.Shown
            then Strip.First
            else Files.Rendering.Layouts.Tabs.First_Showing (Strip, Active)),
         Active => Active,
         Count  => Strip.Count,
         Shown  => Strip.Shown);
      Files.Controller.Show_Tabs
        (Model, Paths, Active, Bar.First,
         Can_Reopen =>
           not Runtime.Closed_Tabs.Is_Empty
           and then not (Runtime.Closed_Are_Gone
                         and then Files.Model.Context_Menu.Is_Open (Model)
                         and then Files.Model.Context_Menu.Target_Of (Model) = Files.UI_Types.Context_Menu_Tab));
   end Name_Pane;

   --  Both panes' tabs told to their models.
   procedure Name_Tabs (Runtime : in out Runtime_Window) is
   begin
      Name_Pane
        (Runtime, Runtime.Model, Runtime.Tabs, Runtime.Active_Tab, Runtime.Tab_Bar,
         Natural (Geometry_Of (Runtime).Frame_W));
      if Runtime.Split then
         declare
            Full_W, Full_H : Glfw.Size := 0;
         begin
            Glfw.Windows.Get_Framebuffer_Size (As_Window (Runtime.Handle), Full_W, Full_H);
            Name_Pane
              (Runtime, Runtime.Other.Model, Runtime.Other.Tabs, Runtime.Other.Active_Tab, Runtime.Other.Tab_Bar,
               Panes.Place_Of (Runtime, Natural (Full_W), 0).Other_Frame_W);
         end;
      end if;
   end Name_Tabs;

   --  How long a tab let go outside its window waits for the pointer to come
   --  into another one, where the system does not tell where windows are.
   Enter_Wait : constant Ada.Real_Time.Time_Span := Ada.Real_Time.Milliseconds (250);

   type Under_Point is record
      --  The window under a point outside the Source-th; 0 for none.
      Window : Natural := 0;
      X, Y   : Glfw.Input.Mouse.Coordinate := 0.0;
      --  Whether the system tells where windows are (Wayland does not: every
      --  one is at 0, 0).
      Known  : Boolean := False;
   end record;

   --  The window on top at X, Y in the Source-th window's coordinates, and
   --  the point in its own.
   function Window_Under
     (Source : Positive; X, Y : Glfw.Input.Mouse.Coordinate) return Under_Point
   is
      Result         : Under_Point;
      From_X, From_Y : Glfw.Windows.Coordinate := 0;
      At_X, At_Y     : Glfw.Windows.Coordinate := 0;
      Window_W       : Glfw.Size := 0;
      Window_H       : Glfw.Size := 0;
      Here_X, Here_Y : Glfw.Input.Mouse.Coordinate;
   begin
      Glfw.Windows.Get_Position (As_Window (Runtime_Windows (Source).Handle), From_X, From_Y);
      Result.Known := From_X /= 0 or else From_Y /= 0;
      for Index in Runtime_Windows.First_Index .. Runtime_Windows.Last_Index loop
         if Index /= Source and then Is_Live (Runtime_Windows (Index)) then
            Glfw.Windows.Get_Position (As_Window (Runtime_Windows (Index).Handle), At_X, At_Y);
            Result.Known := Result.Known or else At_X /= 0 or else At_Y /= 0;
            Glfw.Windows.Get_Size (As_Window (Runtime_Windows (Index).Handle), Window_W, Window_H);
            Here_X := X + Glfw.Input.Mouse.Coordinate (From_X) - Glfw.Input.Mouse.Coordinate (At_X);
            Here_Y := Y + Glfw.Input.Mouse.Coordinate (From_Y) - Glfw.Input.Mouse.Coordinate (At_Y);
            if Files.Application.Window_Policy.Cursor_Is_Inside_Window (Here_X, Here_Y, Window_W, Window_H)
              and then (Result.Window = 0
                        or else Runtime_Windows (Index).Focused_At > Runtime_Windows (Result.Window).Focused_At)
            then
               Result := (Window => Index, X => Here_X, Y => Here_Y, Known => Result.Known);
            end if;
         end if;
      end loop;
      return (if Result.Known then Result else (others => <>));
   end Window_Under;

   --  The window the pointer came into since a tab was let go, and where.
   function Window_Entered (Source : Positive; Since : Ada.Real_Time.Time) return Under_Point is
      Result : Under_Point;
   begin
      for Index in Runtime_Windows.First_Index .. Runtime_Windows.Last_Index loop
         if Index /= Source and then Is_Live (Runtime_Windows (Index))
           and then Runtime_Windows (Index).Handle.Pointer_Inside
           and then Runtime_Windows (Index).Handle.Entered_At >= Since
         then
            Result.Window := Index;
            Gestures.Read_Cursor (Runtime_Windows (Index), Result.X, Result.Y);
         end if;
      end loop;
      return Result;
   end Window_Entered;

   --  Where a tab let go at Over comes in, 0 for nowhere (Gestures.Join_Place).
   function Join_Place (Over : Under_Point) return Natural is
     (Gestures.Join_Place
        (Runtime_Windows (Over.Window), Over.X - Panes.Window_X (Runtime_Windows (Over.Window)), Over.Y));

   --  Mark, in the window a tab is dragged over from another, where it would
   --  come in.
   procedure Mark_Join is
      Over : Under_Point;
      X, Y : Glfw.Input.Mouse.Coordinate;
   begin
      for Runtime of Runtime_Windows loop
         Runtime.Join_Mark := 0;
      end loop;
      for Index in Runtime_Windows.First_Index .. Runtime_Windows.Last_Index loop
         if Runtime_Windows (Index).Tab_Drag /= 0 and then Is_Live (Runtime_Windows (Index))
           and then Runtime_Windows (Index).Handle.Left_Mouse_Down
           and then Runtime_Windows (Index).Handle.Drag_Moved
         then
            Gestures.Read_Cursor (Runtime_Windows (Index), X, Y);
            declare
               Window_W, Window_H : Glfw.Size := 0;
            begin
               Glfw.Windows.Get_Size (As_Window (Runtime_Windows (Index).Handle), Window_W, Window_H);
               if not Files.Application.Window_Policy.Cursor_Is_Inside_Window (X, Y, Window_W, Window_H) then
                  Over := Window_Under (Index, X, Y);
               end if;
            end;
            if Over.Window /= 0 and then Is_Browser (Runtime_Windows (Over.Window).Model) then
               Runtime_Windows (Over.Window).Join_Mark :=
                 Join_Place (Over);
            end if;
            return;
         end if;
      end loop;
   end Mark_Join;

   --  New windows asked for, opened once the windows are no longer walked.
   --  A tab moved into a window of its own brings its model: its
   --  selection, history and work go with it.
   type New_Window is record
      Path   : Ada.Strings.Unbounded.Unbounded_String;
      Asker  : Positive;
      Moved  : Boolean := False;
      Model  : Files.Model.Window_Model;
      --  Into this window, at a place among its tabs; 0 for a new one.
      Into   : Natural := 0;
      Place  : Positive := 1;
      Seen   : Files.Settings.Settings_Model;
      --  The saved search it opens with; "" for none.
      Search : Ada.Strings.Unbounded.Unbounded_String;
   end record;
   package New_Window_Vectors is new Ada.Containers.Vectors (Positive, New_Window);
   Wanted : New_Window_Vectors.Vector;

   --  Take a tab out of the Source-th window: into the window it was let go
   --  over, at the tab bar or toolbar, else into one of its own. The only
   --  tab, let go anywhere else, stays; going, it takes its window (or pane)
   --  with it.
   procedure Detach (Source : Positive; Tab : Positive) is
      Off     : constant Tab_Let_Go := Runtime_Windows (Source).Tab_Off;
      Count   : constant Positive := Tab_Count (Runtime_Windows (Source));
      Over    : Under_Point;
      Leaving : New_Window;
   begin
      if Tab > Count then
         Runtime_Windows (Source).Tab_Off := (others => <>);
         return;
      end if;
      if Off.Outside then
         Over := Window_Under (Source, Off.X, Off.Y);
         if not Over.Known then
            Over := Window_Entered (Source, Off.At_Time);
            if Over.Window = 0 and then Ada.Real_Time.Clock < Off.At_Time + Enter_Wait then
               --  Asked again on the next pass.
               Files.Controller.Ask_For_Tab_Window (Runtime_Windows (Source).Model, Tab);
               return;
            end if;
         end if;
      end if;
      Runtime_Windows (Source).Tab_Off := (others => <>);
      if Over.Window /= 0 and then Is_Browser (Runtime_Windows (Over.Window).Model) then
         if Panes.Under_Other (Runtime_Windows (Over.Window), Over.X) then
            Panes.Switch (Runtime_Windows (Over.Window));
         end if;
         Leaving.Place := Positive'Max (1, Join_Place (Over));
         if Join_Place (Over) /= 0 then
            Leaving.Into := Over.Window;
         end if;
      end if;
      if Count < 2 and then Leaving.Into = 0 then
         return;
      end if;
      Leaving.Path := To_Unbounded_String (Tab_Path (Runtime_Windows (Source), Tab));
      Leaving.Asker := Source;
      Leaving.Moved := True;
      if Count > 1 then
         Remove_Tab (Runtime_Windows (Source), Tab, Leaving.Model, Leaving.Seen);
         --  What changed while it was hidden, as a tab shown again takes it.
         Files.Controller.Adopt_Shared_Settings
           (Leaving.Model, Leaving.Seen, Runtime_Windows (Source).Settings);
         Leaving.Seen := Runtime_Windows (Source).Settings;
      else
         Leaving.Model := Runtime_Windows (Source).Model;
         Leaving.Seen := Runtime_Windows (Source).Settings;
         --  Its jobs and history went with it: what is left ends with none.
         declare
            Nothing : Files.Model.Window_Model;
         begin
            Runtime_Windows (Source).Model := Nothing;
         end;
         Runtime_Windows (Source).Synced_Settings_Revision :=
           Files.Model.Settings_Revision (Runtime_Windows (Source).Model);
         Runtime_Windows (Source).View.Snapshot_Valid := False;
         Forget_Shown_State (Runtime_Windows (Source));
         if Runtime_Windows (Source).Split then
            Panes.Switch (Runtime_Windows (Source));
            Panes.Toggle (Runtime_Windows (Source));
         else
            Glfw.Windows.Set_Should_Close (As_Window (Runtime_Windows (Source).Handle), True);
         end if;
      end if;
      Wanted.Append (Leaving);
   end Detach;
begin
   for Runtime of Runtime_Windows loop
      if Is_Live (Runtime) and then Glfw.Windows.Focused (As_Window (Runtime.Handle)) then
         Runtime.Focused_At := Ada.Real_Time.Clock;
      end if;
   end loop;
   Mark_Join;
   --  A task chosen from the Dock's menu (macOS; elsewhere it starts a
   --  process of its own): New Window on the home folder, a place on
   --  itself, a saved search, each sized as the first window; Files' page on
   --  the web in the browser.
   declare
      Chosen : Hostkit.App_Tasks.App_Task;
      Found  : Boolean;

      --  The saved search Argument names; "" when it names none.
      function Search_In (Argument : String) return String is
         Option : String renames Files.Application.Search_Option;
      begin
         return
           (if Argument'Length > Option'Length
              and then Argument (Argument'First .. Argument'First + Option'Length - 1) = Option
            then Argument (Argument'First + Option'Length .. Argument'Last)
            else "");
      end Search_In;
   begin
      Hostkit.App_Tasks.Take_Chosen (Found, Chosen);
      if Found and then not Chosen.Arguments.Is_Empty
        and then To_String (Chosen.Arguments.Last_Element) = Files.Application.Homepage.Option
      then
         if not Files.Application.Homepage.Open then
            Guikit.Error_Log.Write (Files.Localization.Text ("cli.error.homepage"));
         end if;
      elsif Found and then not Chosen.Arguments.Is_Empty then
         for Index in Runtime_Windows.First_Index .. Runtime_Windows.Last_Index loop
            if Is_Live (Runtime_Windows (Index)) and then Is_Browser (Runtime_Windows (Index).Model) then
               Wanted.Append
                 (New_Window'(Path   =>
                                (if To_String (Chosen.Arguments.Last_Element) = "--new-window"
                                   or else Search_In (To_String (Chosen.Arguments.Last_Element)) /= ""
                                 then To_Unbounded_String (Files.Application.Home_Directory)
                                 else Chosen.Arguments.Last_Element),
                              Asker  => Index,
                              Search => To_Unbounded_String (Search_In (To_String (Chosen.Arguments.Last_Element))),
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
            for Tab of Runtime.Restore_Closed loop
               if Natural (Runtime.Closed_Tabs.Length) < Max_Closed_Tabs then
                  Runtime.Closed_Tabs.Append
                    (Closed_Tab'(Kept => Tab.Kept, At_Place => Tab.Place));
               end if;
            end loop;
            Runtime.Restore_Closed.Clear;
            if Length (Runtime.Search) > 0 then
               declare
                  Name : constant String := To_String (Runtime.Search);
               begin
                  Runtime.Search := Null_Unbounded_String;
                  Files.Controller.Start_Saved_Search
                    (Runtime.Model, Runtime.Settings, To_String (Runtime.Settings_Path), Name);
               end;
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
                  Detach (Index, (if Asked.Tab = 0 then Runtime.Active_Tab else Asked.Tab));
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
                     Runtime.Closed_Are_Gone := not Any_Closed_There (Runtime);
                     Files.Controller.Open_Tab_Menu (Runtime.Model, Asked.X, Asked.Y);
                  end if;
            end case;
            Name_Tabs (Runtime);
         end;
      end if;
   end loop;

   --  First the tabs moved into a window there is: their places in
   --  Runtime_Windows hold until one is appended.
   for Each of Wanted loop
      if Each.Into /= 0 then
         Put_Tab (Runtime_Windows (Each.Into), Each.Model, Each.Seen, Each.Place);
         Name_Tabs (Runtime_Windows (Each.Into));
         Glfw.Windows.Focusing.Request (As_Window (Runtime_Windows (Each.Into).Handle));
      end if;
   end loop;

   for Each of Wanted loop
      if Each.Into = 0 then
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
               Window.Search := Each.Search;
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
      end if;
   end loop;
end Host_Tabs;
