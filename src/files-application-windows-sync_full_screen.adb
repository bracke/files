with Files.Controller;
with Glfw.Windows.Full_Screen;
separate (Files.Application.Windows)
   --  Carry out each window's full screen as its model wants it; a window
   --  the window system took out of full screen (a shortcut of its own)
   --  is wanted back in its frame.
   procedure Sync_Full_Screen (Runtime_Windows : in out Runtime_Window_Vectors.Vector) is
   begin
      for Runtime of Runtime_Windows loop
         if Runtime.Handle /= null then
            declare
               Window : constant not null access Glfw.Windows.Window := As_Window (Runtime.Handle);
               Wanted : constant Boolean := Files.Model.Full_Screen (Runtime.Model);
            begin
               if Runtime.Full_Screen_Applied and then Wanted
                 and then not Glfw.Windows.Full_Screen.Is_Full_Screen (Window)
               then
                  Files.Controller.Note_Full_Screen_Left (Runtime.Model);
                  Runtime.Full_Screen_Applied := False;
               elsif Wanted /= Runtime.Full_Screen_Applied then
                  if Wanted then
                     Glfw.Windows.Full_Screen.Enter (Window, Runtime.Windowed_Place);
                  else
                     Glfw.Windows.Full_Screen.Leave (Window, Runtime.Windowed_Place);
                  end if;
                  Runtime.Full_Screen_Applied := Wanted;
               end if;
            end;
         end if;
      end loop;
   end Sync_Full_Screen;
