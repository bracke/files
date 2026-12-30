with A11y.Geometry;

with Guikit.Mirroring;

with Hostkit.Fs;

with Files.Commands;
with Files.Controller;
with Files.IO.Fs_Primitives;
with Files.Model.Context_Menu;
with Files.Model.Jobs;
with Files.Model.Selection;
with Files.Model.Tabs;
with Files.Rendering.Layouts.Tabs;
with Files.Text_Basics;
with Files.Timing;

separate (Files.Application.Windows.Smoke.Run_Live_Window_Smoke)
   procedure Check_Tabs is
      package Bar renames Files.Rendering.Layouts.Tabs;
      use type Guikit.Draw.Accessibility_Role;

      Limit : constant Ada.Real_Time.Time_Span := Ada.Real_Time.Seconds (10);

      --  The tabs show folders of the check's own: a file is dropped on one.
      --  Its full name, as files lists it: macOS's temporary folder is
      --  reached through a link.
      Base  : constant String :=
        Files.IO.Fs_Primitives.Full_Name (Hostkit.Fs.Create_Temporary_Directory ("files-live-tabs"));
      Inner : constant String := Hostkit.Fs.Join (Base, "inner");

      --  The step that failed first, after which none is tried.
      type Check_Step is
        (No_Step, Bar_Step, Single_New_Step, Single_Again_Step, Kept_Closed_Step, Kept_Step, Handed_Over_Step,
         Second_Window_Step, Second_Placed_Step, Second_Pressed_Step, Join_Marked_Step, Joined_Step,
         Second_Gone_Step, Drag_Scroll_Step, Tooltip_Step, Wheel_Back_Step, Wheel_On_Step,
         Reopen_Step, Reopen_First_Step, Reopened_Closed_Step,
         Fill_Step, Active_In_View_Step, Scroll_Back_Step, Scroll_On_Step, Open_Step, Click_Step,
         New_Button_Step, New_Tab_Shown_Step, Screen_Reader_Step, Mirrored_Step, Mirrored_Back_Step,
         Drag_Step, Middle_Step, Close_Button_Step, Open_For_Menu_Step, First_For_Menu_Step, Menu_Step,
         Menu_All_Gone_Step, Menu_Again_Step,
         Open_For_Drop_Step, Base_Shown_Step, Drop_Step, Window_Step, Window_Closed_Step, Close_Others_Step,
         Split_Step, Tab_In_Pane_Step, Left_Pane_Step, Tab_Of_Other_Pane_Step, Unsplit_Step,
         Pane_Tabs_Closed_Step, Restored_Step, Restored_Tab_Step, Drop_Folders_Step);
      Failed : Check_Step := No_Step;

      --  The window is named by index each time, never held: a tab moved into
      --  a window of its own appends to the windows.
      function Count return Natural is (Natural (Runtime_Windows (1).Tabs.Length));
      function Active return Positive is (Runtime_Windows (1).Active_Tab);

      function Path_Of (Tab : Positive) return String is
        (if Tab = Active then Files.Model.Current_Path (Runtime_Windows (1).Model)
         else Files.Model.Current_Path (Runtime_Windows (1).Tabs (Tab)));

      --  The height of the tab bar in the frame on screen, 0 without one.
      function Shown_Bar_Height (Window : Runtime_Window) return Natural is
        (Files.Rendering.Layouts.Tab_Bar_Rows_Height
           (Window.View.Snapshots (Window.View.Drawn_Slot), Window.Cached_Frame.Layout.Line_Height));

      --  The frame on screen is the shown tab's: its bar, and its own folder
      --  and rows, not those of the tab shown before.
      function Drawn return Boolean is
        (Runtime_Windows (1).Frame_Cache_Valid
         and then To_String (Runtime_Windows (1).View.Snapshots (Runtime_Windows (1).View.Drawn_Slot).Current_Path)
           = Files.Model.Current_Path (Runtime_Windows (1).Model)
         and then Natural (Runtime_Windows (1).View.Snapshots (Runtime_Windows (1).View.Drawn_Slot).Items.Length)
           = Files.Model.Visible_Count (Runtime_Windows (1).Model)
         and then Files.Model.Tabs.Count (Runtime_Windows (1).Model) = Natural'Max (1, Count)
         and then Shown_Bar_Height (Runtime_Windows (1)) > 0);

      function Strip return Bar.Tab_Strip is
        (Bar.Strip_Of
           (Runtime_Windows (1).View.Snapshots (Runtime_Windows (1).View.Drawn_Slot),
            Runtime_Windows (1).Cached_Frame.Layout));

      --  Run the loop's passes until Done holds, or ten seconds; the step
      --  fails then.
      procedure Expect (Step : Check_Step; Done : not null access function return Boolean) is
         Started : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
      begin
         if Failed /= No_Step then
            return;
         end if;
         loop
            Guikit.Vulkan.Poll_Events;
            Event_Loop_Pass (Runtime_Windows, Loop_State);
            if Done.all then
               return;
            end if;
            exit when Files.Timing.Elapsed (Ada.Real_Time.Clock, Started, Limit);
            delay 0.01;
         end loop;
         Failed := Step;
      end Expect;

      procedure Run_Command (Command : Files.Commands.Command_Id) is
         procedure Run (Runtime : in out Runtime_Window) is
            Ignored : constant Files.Controller.Controller_Result :=
              Files.Controller.Execute_Non_Settings_Command (Command, Runtime.Model, Runtime.Settings);
         begin
            null;
         end Run;
      begin
         Run (Runtime_Windows (1));
      end Run_Command;

      procedure Open_Tab (Path : String) is
      begin
         Files.Model.Tabs.Ask
           (Runtime_Windows (1).Model,
            (Kind => Files.Model.Tabs.New_Tab, Path => To_Unbounded_String (Path), others => <>));
      end Open_Tab;

      type Point is record
         X, Y : Natural := 0;
      end record;

      --  The middle of a part of the bar, in frame pixels as laid out.
      function Middle_Of (Part : Bar.Tab_Part; Tab : Natural := 0) return Point is
         Now   : constant Bar.Tab_Strip := Strip;
         Place : constant Bar.Tab_Place := (if Tab = 0 then (others => <>) else Bar.Place_Of (Now, Tab));
         Half  : constant Natural := Now.Button_W / 2;
      begin
         return
           (X =>
              (case Part is
                  when Bar.No_Part        => 0,
                  when Bar.Tab_Part_Name  => Place.X + Place.Width / 2,
                  when Bar.Tab_Part_Close => Place.Close_X + Place.Close_Width / 2,
                  when Bar.New_Button     => Now.New_X + Half,
                  when Bar.Earlier_Button => Half,
                  when Bar.Later_Button   => Now.Later_X + Half),
            Y => Shown_Bar_Height (Runtime_Windows (1)) / 2);
      end Middle_Of;

      --  A button change at a point of the active pane's frame, as GLFW
      --  reports it.
      function Event_At
        (At_Point : Point; Button : Guikit.Input.Mouse_Buttons.Button_Kind; Pressed, Dragged : Boolean)
         return Guikit.Input.Mouse_Buttons.Button_Event
      is
         Geometry     : constant Window_Geometry := Geometry_Of (Runtime_Windows (1));
         Full_W, Tall : Glfw.Size := 0;
         Shown_X      : constant Natural :=
           Files.Application.Window_Policy.Frame_X (At_Point.X, Natural (Geometry.Frame_W));
         Left         : Float := 0.0;
      begin
         Glfw.Windows.Get_Size (As_Window (Runtime_Windows (1).Handle), Full_W, Tall);
         if Runtime_Windows (1).Right_Active then
            Left := Float (Full_W) - Float (Geometry.Window_W);
         end if;
         return
           (Button    => Button,
            Pressed   => Pressed,
            X         =>
              Glfw.Input.Mouse.Coordinate
                (Left + Float (Shown_X) * Float (Geometry.Window_W) / Float (Geometry.Frame_W)),
            Y         =>
              Glfw.Input.Mouse.Coordinate
                (Float (At_Point.Y) * Float (Geometry.Window_H) / Float (Geometry.Frame_H)),
            Modifiers => Guikit.Input.No_Modifiers,
            Dragged   => Dragged,
            At_Time   => Ada.Real_Time.Clock);
      end Event_At;

      --  The left button pressed at one point and let go at another.
      procedure Press_And_Release (From, To : Point; Dragged : Boolean := False) is
         Left : constant Guikit.Input.Mouse_Buttons.Button_Kind := Guikit.Input.Mouse_Buttons.Left_Mouse_Button;
      begin
         Runtime_Windows (1).Handle.Pending_Mouse.Append (Event_At (From, Left, Pressed => True, Dragged => False));
         Runtime_Windows (1).Handle.Pending_Mouse.Append (Event_At (To, Left, Pressed => False, Dragged => Dragged));
      end Press_And_Release;

      procedure Click (Part : Bar.Tab_Part; Tab : Natural := 0) is
         Where : constant Point := Middle_Of (Part, Tab);
      begin
         if Failed = No_Step then
            Press_And_Release (Where, Where);
         end if;
      end Click;

      --  The right button pressed on the second tab.
      procedure Right_Press_Second is
      begin
         if Failed = No_Step then
            Runtime_Windows (1).Handle.Pending_Mouse.Append
              (Event_At
                 (Middle_Of (Bar.Tab_Part_Name, 2), Guikit.Input.Mouse_Buttons.Right_Mouse_Button,
                  Pressed => True, Dragged => False));
         end if;
      end Right_Press_Second;

      function One_Drawn return Boolean is (Count = 0 and then Drawn);
      function Two_Drawn return Boolean is (Count = 2 and then Drawn);
      function Three_Drawn return Boolean is (Count = 3 and then Drawn);
      function First_Shown return Boolean is (Active = 1 and then Drawn);
      function Second_Shown return Boolean is (Active = 2 and then Drawn);
      function Third_Shown return Boolean is (Active = 3 and then Drawn);
      function One_Left return Boolean is (Count = 0);
      function Two_Windows return Boolean is (Natural (Runtime_Windows.Length) = 2);
      function One_Window return Boolean is (Natural (Runtime_Windows.Length) = 1);
      function Menu_Open return Boolean is
        (Active = 2 and then Files.Model.Context_Menu.Is_Open (Runtime_Windows (1).Model));
      function Menu_Without_Reopen return Boolean is
        (Menu_Open and then not Files.Model.Can_Reopen_Tab (Runtime_Windows (1).Model));
      function Menu_With_Reopen return Boolean is
        (Menu_Open and then Files.Model.Can_Reopen_Tab (Runtime_Windows (1).Model));
      --  The file is there and the paste is over: while it runs, its
      --  progress panel owns the pointer.
      function Dropped return Boolean is
        (Files.IO.Fs_Primitives.File_Exists (Hostkit.Fs.Join (Inner, "dropped.txt"))
         and then not Files.Model.Jobs.Foreground_Job_Is_Active (Runtime_Windows (1).Model)
         and then Drawn);
      function Split_Drawn return Boolean is
        (Runtime_Windows (1).Split and then Runtime_Windows (1).Other.Frame_Valid);
      function Left_Again return Boolean is (not Runtime_Windows (1).Right_Active);
      function Right_First return Boolean is
        (Runtime_Windows (1).Right_Active and then Active = 1);
      function Unsplit return Boolean is (not Runtime_Windows (1).Split);

      --  The tabs closed, by where they were.
      Closed_First, Closed_Second : Unbounded_String;

      function Kept_Selection return Boolean is
        (Count = 3 and then Active = 2 and then Drawn
         and then Files.Model.Selection.Selected_Name (Runtime_Windows (1).Model) = "dropped.txt");
      function Handed_Over return Boolean is
        (Count = 3 and then Active = 3 and then Drawn and then Path_Of (3) = Inner);

      function Reopened return Boolean is
        (Count = 2 and then Active = 2 and then Drawn and then Path_Of (2) = To_String (Closed_Second));
      function Reopened_First return Boolean is
        (Count = 3 and then Active = 1 and then Drawn and then Path_Of (1) = To_String (Closed_First));

      --  The pointer rested at a point of the frame, until let go.
      procedure Place_Pointer (At_Point : Point) is
         Where : constant Guikit.Input.Mouse_Buttons.Button_Event :=
           Event_At (At_Point, Guikit.Input.Mouse_Buttons.Left_Mouse_Button, Pressed => False, Dragged => False);
      begin
         Runtime_Windows (1).Handle.Placed_X := Where.X;
         Runtime_Windows (1).Handle.Placed_Y := Where.Y;
         Runtime_Windows (1).Handle.Pointer_Placed := True;
      end Place_Pointer;

      --  The tooltip drawn holds the third tab's whole path, over as many
      --  rows as it takes.
      function Tooltip_Shown return Boolean is
         Shown : Unbounded_String;
      begin
         for Row of Runtime_Windows (1).Cached_Frame.Overlay_Text loop
            Append (Shown, Row.Text);
         end loop;
         return Drawn and then Index (Shown, Path_Of (3)) > 0;
      end Tooltip_Shown;

      --  As a screen reader activates the node drawn over a tab.
      procedure Ask_For_First_Tab is
         Item : A11y.Hosts.Request;
      begin
         for Node of Runtime_Windows (1).Cached_Frame.Accessibility loop
            if Node.Role = Guikit.Draw.Role_Tab then
               Item.Bounds :=
                 (Origin => (X => A11y.Geometry.Coordinate (Node.X), Y => A11y.Geometry.Coordinate (Node.Y)),
                  Extent => (Width  => A11y.Geometry.Length (Node.Width),
                             Height => A11y.Geometry.Length (Node.Height)));
               Perform_Accessibility_Request (Runtime_Windows (1), Item);
               return;
            end if;
         end loop;
      end Ask_For_First_Tab;

      --  The middle of the drawn item of this name; the origin if none is.
      function Item_Named (Name : String) return Point is
         Snapshot : constant Files.Rendering.View_Snapshot :=
           Runtime_Windows (1).View.Snapshots (Runtime_Windows (1).View.Drawn_Slot);
      begin
         for Cell of Files.Rendering.Layouts.Calculate_Item_Layout
           (Snapshot, Runtime_Windows (1).Cached_Frame.Layout,
            Files.Rendering.Cell_Height_For (Runtime_Windows (1).Font_Pixel_Size))
         loop
            if To_String (Files.Model.Visible_Item (Runtime_Windows (1).Model, Cell.Visible_Index).Name) = Name then
               return (Cell.X + Cell.Width / 2, Cell.Y + Cell.Height / 2);
            end if;
         end loop;
         return (0, 0);
      end Item_Named;

      --  A window's left button held down with the pointer placed, a tab
      --  dragged; and let go again.
      procedure Hold (Window : Positive; Tab : Positive) is
      begin
         Runtime_Windows (Window).Tab_Drag := Tab;
         Runtime_Windows (Window).Handle.Placed_Down := True;
         Runtime_Windows (Window).Handle.Left_Mouse_Down := True;
         Runtime_Windows (Window).Handle.Drag_Moved := True;
      end Hold;

      procedure Let_Go (Window : Positive) is
      begin
         Runtime_Windows (Window).Handle.Placed_Down := False;
         Runtime_Windows (Window).Handle.Left_Mouse_Down := False;
         Runtime_Windows (Window).Handle.Drag_Moved := False;
         Runtime_Windows (Window).Handle.Pointer_Placed := False;
      end Let_Go;

      --  How far the second window's corner is from the first one's.
      procedure Second_Offset (X, Y : out Glfw.Windows.Coordinate) is
         First_X, First_Y : Glfw.Windows.Coordinate;
      begin
         Glfw.Windows.Get_Position (As_Window (Runtime_Windows (1).Handle), First_X, First_Y);
         Glfw.Windows.Get_Position (As_Window (Runtime_Windows (2).Handle), X, Y);
         X := X - First_X;
         Y := Y - First_Y;
      end Second_Offset;

      --  A second window's only tab dragged onto the first one's tab bar:
      --  marked there while it is held, then it comes in and its window goes.
      procedure Check_Join is
         use type Glfw.Input.Mouse.Coordinate;
         Second_X, Second_Y : Glfw.Windows.Coordinate;
         Dropped_At         : Guikit.Input.Mouse_Buttons.Button_Event;

         function Below_First return Boolean is
         begin
            Second_Offset (Second_X, Second_Y);
            return Second_Y > 60 and then Runtime_Windows (2).Frame_Cache_Valid
              and then Shown_Bar_Height (Runtime_Windows (2)) > 0;
         end Below_First;
         function Pressed return Boolean is (Runtime_Windows (2).Tab_Drag = 1);
         function Marked return Boolean is
           (Runtime_Windows (1).Join_Mark = 1
            and then Runtime_Windows (1).View.Snapshots (Runtime_Windows (1).View.Drawn_Slot).Tab_Drag_Joins);
         function Joined return Boolean is
           (Count = 3 and then Active = 1 and then Path_Of (1) = Inner and then Drawn
            and then Glfw.Windows.Should_Close (As_Window (Runtime_Windows (2).Handle)));
      begin
         if Failed /= No_Step then
            return;
         end if;
         Glfw.Windows.Get_Position (As_Window (Runtime_Windows (1).Handle), Second_X, Second_Y);
         Glfw.Windows.Set_Position (As_Window (Runtime_Windows (2).Handle), Second_X, Second_Y + 200);
         Expect (Second_Placed_Step, Below_First'Access);
         if Failed /= No_Step then
            return;
         end if;
         Dropped_At :=
           Event_At
             ((X => Bar.Place_Of (Strip, 1).Width / 4, Y => Middle_Of (Bar.Tab_Part_Name, 1).Y),
              Guikit.Input.Mouse_Buttons.Left_Mouse_Button, Pressed => False, Dragged => True);
         Dropped_At.X := Dropped_At.X - Glfw.Input.Mouse.Coordinate (Second_X);
         Dropped_At.Y := Dropped_At.Y - Glfw.Input.Mouse.Coordinate (Second_Y);
         Runtime_Windows (2).Handle.Pending_Mouse.Append
           (Guikit.Input.Mouse_Buttons.Button_Event'
              (Button    => Guikit.Input.Mouse_Buttons.Left_Mouse_Button, Pressed => True, X => 40.0, Y => 8.0,
               Modifiers => Guikit.Input.No_Modifiers, Dragged => False, At_Time => Ada.Real_Time.Clock));
         Expect (Second_Pressed_Step, Pressed'Access);
         Runtime_Windows (2).Handle.Placed_X := Dropped_At.X;
         Runtime_Windows (2).Handle.Placed_Y := Dropped_At.Y;
         Runtime_Windows (2).Handle.Pointer_Placed := True;
         Hold (2, Tab => 1);
         Expect (Join_Marked_Step, Marked'Access);
         Let_Go (2);
         Dropped_At.At_Time := Ada.Real_Time.Clock;
         Runtime_Windows (2).Handle.Pending_Mouse.Append (Dropped_At);
         Expect (Joined_Step, Joined'Access);
         Release_Closed_Windows (Runtime_Windows);
         Expect (Second_Gone_Step, One_Window'Access);
      end Check_Join;

      --  More tabs than fit: the shown one is in view, the buttons scroll
      --  the bar and leave the shown tab be.
      procedure Check_Scrolling is
         Most   : constant := 40;
         Before : Bar.Tab_Strip;

         function Another return Boolean is (Count > Before.Count and then Drawn);
         --  Held again each pass: the desk's own pointer over the window lets go.
         function Dragged_Back return Boolean is
         begin
            Hold (1, Tab => Active);
            return Drawn and then Strip.First + 2 <= Before.First;
         end Dragged_Back;
         function Scrolled return Boolean is (Drawn and then Strip.First < Before.First);
         function Back return Boolean is (Drawn and then Strip.First > Before.First);
         function Active_In_View return Boolean is (Drawn and then Bar.Place_Of (Strip, Active).Width > 0);
      begin
         for Tab in 1 .. Most loop
            Before := Strip;
            exit when Failed /= No_Step or else (Before.Scrolls and then Before.First > 3);
            Open_Tab (Inner);
            Expect (Fill_Step, Another'Access);
         end loop;
         Expect (Active_In_View_Step, Active_In_View'Access);
         Before := Strip;
         Click (Bar.Earlier_Button);
         Expect (Scroll_Back_Step, Scrolled'Access);
         Before := Strip;
         Click (Bar.Later_Button);
         Expect (Scroll_On_Step, Back'Access);
         --  The wheel over the bar: up is back, down is on.
         if Failed = No_Step then
            Place_Pointer (Middle_Of (Bar.Tab_Part_Name, Strip.First));
            Before := Strip;
            Runtime_Windows (1).Handle.Pending_Scroll := 1;
            Expect (Wheel_Back_Step, Scrolled'Access);
            Before := Strip;
            Runtime_Windows (1).Handle.Pending_Scroll := -1;
            Expect (Wheel_On_Step, Back'Access);
            Runtime_Windows (1).Handle.Pointer_Placed := False;
         end if;
         --  A dragged tab held over a scroll button scrolls it, tab by tab.
         if Failed = No_Step then
            Before := Strip;
            Place_Pointer (Middle_Of (Bar.Earlier_Button));
            Hold (1, Tab => Active);
            Expect (Drag_Scroll_Step, Dragged_Back'Access);
            Let_Go (1);
            Runtime_Windows (1).Tab_Drag := 0;
         end if;
      end Check_Scrolling;

      --  The window opens a session's tabs in both panes, each with what was
      --  kept of it: drawn scrolled and with its selection, then the hidden
      --  tab shown.
      procedure Check_Restore is
         Many : constant String := Hostkit.Fs.Join (Base, "many");

         function Item_Name (Number : Positive) return String is
           ("item" & Files.Text_Basics.Natural_Text (1000 + Number));

         function Item_Path (Number : Positive) return String is
           (Hostkit.Fs.Join (Many, Item_Name (Number)));

         function Kept (Number : Positive; Scroll : Natural) return Files.Model.Tabs.Kept_Tab is
           (Path     => To_Unbounded_String (Many),
            Back     => Files.Types.String_Vectors.To_Vector (To_Unbounded_String (Base), 1),
            Forward  => Files.Types.String_Vectors.To_Vector (To_Unbounded_String (Inner), 1),
            Selected => Files.Types.String_Vectors.To_Vector (To_Unbounded_String (Item_Path (Number)), 1),
            Primary  => To_Unbounded_String (Item_Path (Number)),
            Scroll   => Scroll);

         function Shows (Model : Files.Model.Window_Model; Number : Positive; Scroll : Natural) return Boolean is
           (Files.Model.Current_Path (Model) = Many
            and then Files.Model.Selection.Selected_Name (Model) = Item_Name (Number)
            and then Files.Model.Main_View_Scroll_Lines (Model) = Scroll
            and then Files.Model.Can_Go_Back (Model) and then Files.Model.Can_Go_Forward (Model));

         function Restored return Boolean is
           (Runtime_Windows (1).Split and then Runtime_Windows (1).Right_Active and then Drawn
            and then Shows (Runtime_Windows (1).Model, 3, 2)
            and then Runtime_Windows (1).View.Snapshots (Runtime_Windows (1).View.Drawn_Slot).Main_View_Scroll_Lines = 2
            and then Runtime_Windows (1).Other.Active_Tab = 2
            and then Shows (Runtime_Windows (1).Other.Model, 2, 5));

         function Many_Shown return Boolean is
           (Files.Model.Current_Path (Runtime_Windows (1).Model) = Many and then Drawn);

         function Left_In_Use return Boolean is (not Runtime_Windows (1).Right_Active and then Drawn);

         function First_Tab_Shown return Boolean is
           (not Runtime_Windows (1).Right_Active and then Active = 1 and then Drawn
            and then Shows (Runtime_Windows (1).Model, 1, 3));
      begin
         if Failed /= No_Step then
            return;
         end if;
         Files.IO.Fs_Primitives.Create_Directory (Many);
         for Number in 1 .. 400 loop
            Files.IO.Fs_Primitives.Create_Directory (Item_Path (Number));
         end loop;
         --  The window's own folder is the session's first tab, as at a start.
         Open_Tab (Many);
         Expect (Restored_Step, Many_Shown'Access);
         Run_Command (Files.Commands.Close_Other_Tabs_Command);
         Expect (Restored_Step, One_Left'Access);
         Runtime_Windows (1).Restore_Tabs.Append (Kept (1, 3));
         Runtime_Windows (1).Restore_Tabs.Append (Kept (2, 5));
         Runtime_Windows (1).Restore_Active := 2;
         Runtime_Windows (1).Restore_Pane.Append (Kept (3, 2));
         Runtime_Windows (1).Restore_Pane_Focused := True;
         Expect (Restored_Step, Restored'Access);
         if Failed = No_Step then
            Run_Command (Files.Commands.Switch_Pane_Command);
            Expect (Restored_Tab_Step, Left_In_Use'Access);
            Run_Command (Files.Commands.Previous_Tab_Command);
            Expect (Restored_Tab_Step, First_Tab_Shown'Access);
         end if;
      end Check_Restore;

      --  The third tab dragged below the toolbar.
      procedure Drag_Out is
      begin
         if Failed = No_Step then
            declare
               Below : constant Point :=
                 (X => Middle_Of (Bar.Tab_Part_Name, 3).X, Y => Runtime_Windows (1).Cached_Frame.Layout.Main_Y + 40);
            begin
               Press_And_Release (Middle_Of (Bar.Tab_Part_Name, 3), Below, Dragged => True);
            end;
         end if;
      end Drag_Out;
   begin
      if Base = "" then
         return;
      end if;
      Files.IO.Fs_Primitives.Create_Path (Inner);
      declare
         File : Ada.Text_IO.File_Type;
      begin
         Hostkit.Fs.Create_Text (File, Path => Hostkit.Fs.Join (Base, "dropped.txt"));
         Ada.Text_IO.Close (File);
      end;

      --  One tab has its bar too, and its New Tab button.
      Expect (Bar_Step, One_Drawn'Access);
      Click (Bar.New_Button);
      Expect (Single_New_Step, Two_Drawn'Access);
      Click (Bar.Tab_Part_Close, 2);
      Expect (Single_Again_Step, One_Drawn'Access);

      --  A click shows a tab, the New Tab button opens one.
      Open_Tab (Inner);
      Expect (Open_Step, Two_Drawn'Access);
      Click (Bar.Tab_Part_Name, 1);
      Expect (Click_Step, First_Shown'Access);
      Click (Bar.New_Button);
      Expect (New_Button_Step, Three_Drawn'Access);
      Expect (New_Tab_Shown_Step, Second_Shown'Access);

      --  The pointer resting on a tab, not the shown one, tells its path.
      if Failed = No_Step then
         Place_Pointer (Middle_Of (Bar.Tab_Part_Name, 3));
         Expect (Tooltip_Step, Tooltip_Shown'Access);
         Runtime_Windows (1).Handle.Pointer_Placed := False;
      end if;

      --  A screen reader's request shows a tab.
      if Failed = No_Step then
         Ask_For_First_Tab;
      end if;
      Expect (Screen_Reader_Step, First_Shown'Access);

      --  In a mirrored window the first tab is at the right.
      if Failed = No_Step then
         Guikit.Mirroring.Set_Mirrored_Layout (True);
         Click (Bar.Tab_Part_Name, 3);
         Expect (Mirrored_Step, Third_Shown'Access);
         Guikit.Mirroring.Set_Mirrored_Layout (False);
         Runtime_Windows (1).Frame_Cache_Valid := False;
         Expect (Mirrored_Back_Step, Third_Shown'Access);
      end if;

      --  A tab dragged along the bar moves, and stays the shown one.
      if Failed = No_Step then
         Press_And_Release (Middle_Of (Bar.Tab_Part_Name, 1), Middle_Of (Bar.Tab_Part_Name, 2), Dragged => True);
      end if;
      Expect (Drag_Step, Second_Shown'Access);

      --  A middle press closes the tab under it, the close button its own.
      if Failed = No_Step then
         Closed_First := To_Unbounded_String (Path_Of (1));
         Runtime_Windows (1).Handle.Pending_Middle.Append
           (Event_At
              (Middle_Of (Bar.Tab_Part_Name, 1), Guikit.Input.Mouse_Buttons.Left_Mouse_Button,
               Pressed => True, Dragged => False));
      end if;
      Expect (Middle_Step, Two_Drawn'Access);
      if Failed = No_Step then
         Closed_Second := To_Unbounded_String (Path_Of (2));
      end if;
      Click (Bar.Tab_Part_Close, 2);
      Expect (Close_Button_Step, One_Left'Access);

      --  Both opened again, the last closed first, each where it was.
      Run_Command (Files.Commands.Reopen_Closed_Tab_Command);
      Expect (Reopen_Step, Reopened'Access);
      Run_Command (Files.Commands.Reopen_Closed_Tab_Command);
      Expect (Reopen_First_Step, Reopened_First'Access);
      Run_Command (Files.Commands.Close_Other_Tabs_Command);
      Expect (Reopened_Closed_Step, One_Left'Access);

      --  A right press shows the tab with its menu.
      Open_Tab (Base);
      Expect (Open_For_Menu_Step, Two_Drawn'Access);
      Click (Bar.Tab_Part_Name, 1);
      Expect (First_For_Menu_Step, First_Shown'Access);
      Right_Press_Second;
      Expect (Menu_Step, Menu_Open'Access);
      Run_Command (Files.Commands.Close_Overlay_Command);
      --  It offers a closed tab again only while one's folder is there.
      declare
         Closed : constant Closed_Tab_Vectors.Vector := Runtime_Windows (1).Closed_Tabs;
         Gone   : Closed_Tab;
      begin
         Gone.Kept.Path := To_Unbounded_String (Hostkit.Fs.Join (Base, "gone"));
         Runtime_Windows (1).Closed_Tabs.Clear;
         Runtime_Windows (1).Closed_Tabs.Append (Gone);
         Right_Press_Second;
         Expect (Menu_All_Gone_Step, Menu_Without_Reopen'Access);
         Run_Command (Files.Commands.Close_Overlay_Command);
         Gone.Kept.Path := To_Unbounded_String (Base);
         Runtime_Windows (1).Closed_Tabs.Append (Gone);
         Right_Press_Second;
         Expect (Menu_Again_Step, Menu_With_Reopen'Access);
         Run_Command (Files.Commands.Close_Overlay_Command);
         Runtime_Windows (1).Closed_Tabs := Closed;
      end;

      --  A file dropped on another tab goes into its folder.
      Open_Tab (Inner);
      Expect (Open_For_Drop_Step, Three_Drawn'Access);
      Click (Bar.Tab_Part_Name, 2);
      Expect (Base_Shown_Step, Second_Shown'Access);
      --  Closed and opened again, it has its selection as before.
      if Failed = No_Step then
         declare
            Item : constant Files.Types.String_Vectors.Vector :=
              Files.Types.String_Vectors.To_Vector
                (To_Unbounded_String (Hostkit.Fs.Join (Base, "dropped.txt")), 1);
         begin
            Files.Model.Selection.Restore (Runtime_Windows (1).Model, Item, To_String (Item.First_Element));
         end;
      end if;
      Click (Bar.Tab_Part_Close, 2);
      Expect (Kept_Closed_Step, Two_Drawn'Access);
      Run_Command (Files.Commands.Reopen_Closed_Tab_Command);
      Expect (Kept_Step, Kept_Selection'Access);
      if Failed = No_Step and then Path_Of (3) = Path_Of (2) then
         Failed := Drop_Folders_Step;
      end if;
      if Failed = No_Step then
         Press_And_Release (Item_Named ("dropped.txt"), Middle_Of (Bar.Tab_Part_Name, 3), Dragged => True);
      end if;
      Expect (Drop_Step, Dropped'Access);

      --  A tab dragged below the toolbar gets a window of its own.
      Drag_Out;
      Expect (Window_Step, Two_Windows'Access);
      if Natural (Runtime_Windows.Length) = 2 then
         Glfw.Windows.Set_Should_Close (As_Window (Runtime_Windows (2).Handle), True);
         Release_Closed_Windows (Runtime_Windows);
      end if;
      Expect (Window_Closed_Step, One_Window'Access);

      --  The window left can open the closed one's tab again; dragged out
      --  once more, it is dragged back in.
      Run_Command (Files.Commands.Reopen_Closed_Tab_Command);
      Expect (Handed_Over_Step, Handed_Over'Access);
      Drag_Out;
      Expect (Second_Window_Step, Two_Windows'Access);
      Check_Join;

      Check_Scrolling;
      Run_Command (Files.Commands.Close_Other_Tabs_Command);
      Expect (Close_Others_Step, One_Left'Access);

      --  Split: a click on the other pane's tab makes that pane the active
      --  one and shows the tab.
      Run_Command (Files.Commands.Toggle_Split_View_Command);
      Expect (Split_Step, Split_Drawn'Access);
      if Failed = No_Step then
         Run_Command (Files.Commands.Switch_Pane_Command);
         Event_Loop_Pass (Runtime_Windows, Loop_State);
         Open_Tab (Inner);
         Expect (Tab_In_Pane_Step, Second_Shown'Access);
         declare
            From    : constant Point := Middle_Of (Bar.Tab_Part_Name, 1);
            Left    : constant Guikit.Input.Mouse_Buttons.Button_Kind :=
              Guikit.Input.Mouse_Buttons.Left_Mouse_Button;
            Press   : constant Guikit.Input.Mouse_Buttons.Button_Event :=
              Event_At (From, Left, Pressed => True, Dragged => False);
            Release : constant Guikit.Input.Mouse_Buttons.Button_Event :=
              Event_At (From, Left, Pressed => False, Dragged => False);
         begin
            Run_Command (Files.Commands.Switch_Pane_Command);
            Expect (Left_Pane_Step, Left_Again'Access);
            Runtime_Windows (1).Handle.Pending_Mouse.Append (Press);
            Runtime_Windows (1).Handle.Pending_Mouse.Append (Release);
         end;
         Expect (Tab_Of_Other_Pane_Step, Right_First'Access);
         Run_Command (Files.Commands.Toggle_Split_View_Command);
         Expect (Unsplit_Step, Unsplit'Access);
         Run_Command (Files.Commands.Close_Other_Tabs_Command);
         Expect (Pane_Tabs_Closed_Step, One_Left'Access);
      end if;
      Check_Restore;

      Guikit.Mirroring.Set_Mirrored_Layout (False);
      Files.IO.Fs_Primitives.Delete_Tree_If_Present (Base);
      Result.Tab_Clicked := Failed = No_Step;
      Files.Diagnostics.Trace
        ("Files.Application.Windows.Smoke", "tabs-failed=" & '"' & Failed'Image & '"');
   end Check_Tabs;
