with Files.Commands;
with Files.Controller;
with Files.Timing;

separate (Files.Application.Windows.Smoke.Run_Live_Window_Smoke)
   procedure Check_Split is
      Window : Runtime_Window renames Runtime_Windows (1);
      Limit  : constant Ada.Real_Time.Time_Span := Ada.Real_Time.Seconds (10);

      procedure Toggle is
         Ignored : constant Files.Controller.Controller_Result :=
           Files.Controller.Execute_Non_Settings_Command
             (Files.Commands.Toggle_Split_View_Command, Window.Model, Window.Settings);
      begin
         null;
      end Toggle;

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

      Submitted : Natural := 0;

      function Both_Drawn return Boolean is
         Frame_W, Frame_H : Glfw.Size;
         Drawn            : constant Guikit.Vulkan.Renderer_Diagnostics := Guikit.Vulkan.Diagnostics (Window.Vulkan);
      begin
         Glfw.Windows.Get_Framebuffer_Size (As_Window (Window.Handle), Frame_W, Frame_H);
         return Window.Split
           and then Window.Other.Frame_Valid
           and then not Window.Other.Frame.Text.Is_Empty
           and then Drawn.Last_Framebuffer_Frame > Submitted
           and then Drawn.Frame_Width = Natural (Frame_W);
      end Both_Drawn;

      function Right_Is_Active return Boolean is (Window.Right_Active);

      function Settings_Taken_In return Boolean is
        (Window.Other.Settings.Show_Hidden_Files = Window.Settings.Show_Hidden_Files);

      function Unsplit return Boolean is (not Window.Split);

      Drawn_Both, Switched, Closed : Boolean := False;
   begin
      Submitted := Guikit.Vulkan.Diagnostics (Window.Vulkan).Submitted_Frames;
      Toggle;
      Drawn_Both := Passes_Until (Both_Drawn'Access);
      if Drawn_Both then
         --  What the pane in use changed reaches the other.
         Window.Settings.Show_Hidden_Files := not Window.Settings.Show_Hidden_Files;
         Drawn_Both := Passes_Until (Settings_Taken_In'Access);
         Window.Settings.Show_Hidden_Files := not Window.Settings.Show_Hidden_Files;
         declare
            Width, Height : Glfw.Size;
            At_X, At_Y    : Glfw.Input.Mouse.Coordinate;
         begin
            Glfw.Windows.Get_Size (As_Window (Window.Handle), Width, Height);
            At_X := Glfw.Input.Mouse.Coordinate (Float (Width) * 0.75);
            At_Y := Glfw.Input.Mouse.Coordinate (Float (Height) * 0.5);
            for Pressed in reverse Boolean loop
               Window.Handle.Pending_Mouse.Append
                 (Guikit.Input.Mouse_Buttons.Button_Event'
                    (Button    => Guikit.Input.Mouse_Buttons.Left_Mouse_Button,
                     Pressed   => Pressed,
                     X         => At_X,
                     Y         => At_Y,
                     Modifiers => Guikit.Input.No_Modifiers,
                     Dragged   => False,
                     At_Time   => Ada.Real_Time.Clock));
            end loop;
         end;
         Switched := Passes_Until (Right_Is_Active'Access);
      end if;
      Toggle;
      Closed := Passes_Until (Unsplit'Access);
      Result.Split_Drawn := Drawn_Both and then Switched and then Closed;
      Files.Diagnostics.Trace
        ("Files.Application.Windows.Smoke",
         "split=" & Boolean'Image (Drawn_Both) & Boolean'Image (Switched) & Boolean'Image (Closed));
   end Check_Split;
