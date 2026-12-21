separate (Files.Application.Windows)
   procedure Release_Closed_Windows (Runtime_Windows : in out Runtime_Window_Vectors.Vector) is
   begin
      --  A released window leaves the vector, so its model (listing,
      --  thumbnails, history) is freed instead of kept until exit. Nothing
      --  holds a window by index across passes of the loop. Every window
      --  asked to close is marked first, so one released before another
      --  closing hands that one its settings to take only.
      for Runtime of Runtime_Windows loop
         Runtime.Closing := Runtime.Closing or else Asked_To_Close (Runtime);
      end loop;
      --  The last browser windows going: they are the session kept.
      Save_Session (Runtime_Windows, Closing_Only => True);
      for Index in reverse Runtime_Windows.First_Index .. Runtime_Windows.Last_Index loop
         declare
            Released : Boolean;
         begin
            --  The reference must end before Delete, which tampers.
            declare
               Runtime : Runtime_Window renames Runtime_Windows (Index);
            begin
               if Runtime.Handle /= null and then Runtime.Closing then
                  Release_Window (Runtime);
               end if;
               Released := Runtime.Handle = null;
            end;
            if Released then
               --  Closing saved its size or zoom, which may have taken in
               --  another process's change: the windows left take it too
               --  (one closing too only takes it, Share_Settings_From).
               Share_Settings_From (Runtime_Windows, Index);
               Runtime_Windows.Delete (Index);
            end if;
         end;
      end loop;
   end Release_Closed_Windows;
