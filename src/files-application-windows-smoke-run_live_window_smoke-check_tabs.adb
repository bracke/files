with Files.Commands;
with Files.Controller;
with Files.Timing;

separate (Files.Application.Windows.Smoke.Run_Live_Window_Smoke)
   procedure Check_Tabs is
      Window : Runtime_Window renames Runtime_Windows (1);
      Limit  : constant Ada.Real_Time.Time_Span := Ada.Real_Time.Seconds (10);

      procedure Run_Command (Command : Files.Commands.Command_Id) is
         Ignored : constant Files.Controller.Controller_Result :=
           Files.Controller.Execute_Non_Settings_Command (Command, Window.Model, Window.Settings);
      begin
         null;
      end Run_Command;

      --  Run the loop's passes until Done holds, or ten seconds.
      function Passes_Until (Done : not null access function return Boolean) return Boolean is
         Started : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
      begin
         loop
            Guikit.Vulkan.Poll_Events;
            Event_Loop_Pass (Runtime_Windows, Loop_State);
            if Done.all then
               return True;
            end if;
            exit when Files.Timing.Elapsed (Ada.Real_Time.Clock, Started, Limit);
            delay 0.01;
         end loop;
         return False;
      end Passes_Until;

      --  The second tab shown, and a frame with the bar drawn for it.
      function Second_Drawn return Boolean is
        (Window.Active_Tab = 2
         and then Window.Frame_Cache_Valid
         and then Files.Rendering.Layouts.Tab_Bar_Rows_Height (Window.Cached_Frame.Layout) > 0);

      function First_Shown return Boolean is (Window.Active_Tab = 1);

      function One_Left return Boolean is (Window.Tabs.Is_Empty);

      Opened, Clicked, Closed : Boolean := False;
   begin
      Run_Command (Files.Commands.New_Tab_Command);
      Opened := Passes_Until (Second_Drawn'Access);
      if Opened then
         declare
            Geometry : constant Window_Geometry := Geometry_Of (Window);
            Layout   : Files.Rendering.Layout_Metrics renames Window.Cached_Frame.Layout;
            Place    : constant Files.Rendering.Layouts.Tab_Place :=
              Files.Rendering.Layouts.Tab_Place_Of (Layout, 2, 1);
            --  The middle of the first tab, as the frame is shown.
            Frame_X  : constant Natural :=
              Files.Application.Window_Policy.Frame_X (Place.X + Place.Width / 2, Natural (Geometry.Frame_W));
            Frame_Y  : constant Natural :=
              Files.Rendering.Layouts.Tab_Bar_Y (Layout)
              + Files.Rendering.Layouts.Tab_Bar_Rows_Height (Layout) / 2;
         begin
            for Pressed in reverse Boolean loop
               Window.Handle.Pending_Mouse.Append
                 (Guikit.Input.Mouse_Buttons.Button_Event'
                    (Button    => Guikit.Input.Mouse_Buttons.Left_Mouse_Button,
                     Pressed   => Pressed,
                     X         =>
                       Glfw.Input.Mouse.Coordinate
                         (Float (Frame_X) * Float (Geometry.Window_W) / Float (Geometry.Frame_W)),
                     Y         =>
                       Glfw.Input.Mouse.Coordinate
                         (Float (Frame_Y) * Float (Geometry.Window_H) / Float (Geometry.Frame_H)),
                     Modifiers => Guikit.Input.No_Modifiers,
                     Dragged   => False,
                     At_Time   => Ada.Real_Time.Clock));
            end loop;
         end;
         Clicked := Passes_Until (First_Shown'Access);
         Run_Command (Files.Commands.Close_Tab_Command);
         Closed := Passes_Until (One_Left'Access);
      end if;
      Result.Tab_Clicked := Opened and then Clicked and then Closed;
      Files.Diagnostics.Trace
        ("Files.Application.Windows.Smoke",
         "tabs=" & Boolean'Image (Opened) & Boolean'Image (Clicked) & Boolean'Image (Closed));
   end Check_Tabs;
