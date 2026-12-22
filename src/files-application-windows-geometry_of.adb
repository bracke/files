separate (Files.Application.Windows)
   function Geometry_Of (Runtime : Runtime_Window) return Window_Geometry is
   begin
      return Result : Window_Geometry do
         if Runtime.Handle /= null then
            Glfw.Windows.Get_Size (As_Window (Runtime.Handle), Result.Window_W, Result.Window_H);
            Glfw.Windows.Get_Framebuffer_Size (As_Window (Runtime.Handle), Result.Frame_W, Result.Frame_H);
            if Runtime.Split then
               declare
                  Pane : constant Panes.Place :=
                    Panes.Place_Of (Runtime, Natural (Result.Frame_W), Natural (Result.Window_W));
               begin
                  Result.Frame_W := Glfw.Size (Pane.Frame_W);
                  Result.Window_W := Glfw.Size (Pane.Window_W);
               end;
            end if;
         end if;
      end return;
   end Geometry_Of;
