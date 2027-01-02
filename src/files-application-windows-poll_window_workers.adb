separate (Files.Application.Windows)
   procedure Poll_Window_Workers (Runtime_Windows : in out Runtime_Window_Vectors.Vector) is
      procedure Poll (Runtime : in out Runtime_Window) is
      begin
         if Runtime.Handle /= null then
            --  The details wait out a foreground job (a paste, a delete),
            --  as the folder watch does: what the job changes is read once
            --  it is done.
            if not Files.Model.Jobs.Foreground_Job_Is_Active (Runtime.Model) then
               Files.Application.Window_Polls.Poll_Selected_Item_Extra
                 (Runtime.Model, Runtime.Key,
                  Runtime.Settings.Show_Hidden_Files);
            end if;
            --  It asks for nothing while the targets it set still stand
            --  (Targets_Set_For) or a read or job is under way.
            Files.Application.Window_Polls.Update_Folder_Size (Runtime.Model);
            Files.Application.Window_Polls.Poll_Folder_Sizes (Runtime.Model);
            Files.Application.Window_Polls.Poll_Listing_Totals (Runtime.Model, Runtime.Settings.Show_Item_Totals);
            Files.Application.Window_Polls.Poll_Media_Details
              (Runtime.Model, Runtime.Settings.Column_Visible, Runtime.Key);
            Files.Application.Window_Polls.Poll_Tree_Children
              (Runtime.Model, Runtime.Settings, Runtime.Key);
            Files.Application.Window_Polls.Poll_Quick_Look
              (Runtime.Model, Runtime.Key, Zooming => Runtime.Zoom_Slider_Held);
            Files.Controller.Advance_Slideshow (Runtime.Model, Ada.Real_Time.Clock);
            Files.Application.Window_Polls.Poll_Copy_Size (Runtime.Model, Runtime.Key);
            Files.Application.Window_Polls.Poll_Printing (Runtime.Model, Runtime.Key);
            declare
               Changed : Boolean;
            begin
               Files.Application.Window_Polls.Poll_Sound
                 (Runtime.Model, Runtime.Key, Runtime.Film, Changed,
                  Holding => Runtime.Sound_Slider in Files.Sound_Types.Position_Slider);
               --  Shown without the frame being built anew.
               if Changed then
                  Runtime.Present_Grace := Natural'Max (Runtime.Present_Grace, Film_Grace_Frames);
               end if;
            end;
            Files.Controller.Advance_Songs (Runtime.Model);
            Files.Application.Window_Polls.Poll_Connection (Runtime.Model, Runtime.Key);
            Files.Application.Window_Polls.Poll_Handover (Runtime.Model, Runtime.Key);
            Files.Application.Window_Polls.Poll_Old_Trash
              (Runtime.Model, Runtime.Key, Runtime.Settings.Trash_Days, Runtime.Trash_Checked,
               Runtime.Trash_Checked_Days);
            Files.Application.Window_Polls.Poll_Archive_Names (Runtime.Model, Runtime.Key);
            Files.Application.Window_Polls.Poll_Folder_Comparison (Runtime.Model, Runtime.Key);
            Poll_Network_Place (Runtime);
         end if;
      end Poll;
   begin
      For_Each_Window (Runtime_Windows, Poll'Access);
   end Poll_Window_Workers;
