with Files.Model.Quick_Look;
with Files.Model.Settings_Pane;
with Files.Model.Tabs;
separate (Files.Application.Windows)
   procedure Release_Closed_Windows (Runtime_Windows : in out Runtime_Window_Vectors.Vector) is

      --  Another file window stays open: it can open the tabs of one closing
      --  again, those closed in it before included. Each comes in last, the
      --  window's first tab first.
      procedure Hand_Over_Tabs is
         Heir   : Natural := 0;
         Handed : Closed_Tab_Vectors.Vector;

         function Is_Browser (Runtime : Runtime_Window) return Boolean is
           (Runtime.Handle /= null
            and then not Files.Model.Settings_Pane.Is_Window (Runtime.Model)
            and then not Files.Model.Quick_Look.Is_Window (Runtime.Model));

         procedure Hand (Model : Files.Model.Window_Model) is
         begin
            --  A window whose only tab was moved out holds an empty model.
            if Files.Model.Current_Path (Model) /= "" then
               Handed.Append (Closed_Tab'(Kept => Files.Model.Tabs.Keep (Model), At_Place => Positive'Last));
            end if;
         end Hand;

         procedure Hand_All (Model : Files.Model.Window_Model; Tabs : Model_Vectors.Vector; Active : Positive) is
         begin
            if Tabs.Is_Empty then
               Hand (Model);
            end if;
            for Index in reverse Tabs.First_Index .. Tabs.Last_Index loop
               if Index = Active then
                  Hand (Model);
               else
                  Hand (Tabs (Index));
               end if;
            end loop;
         end Hand_All;
      begin
         for Index in Runtime_Windows.First_Index .. Runtime_Windows.Last_Index loop
            if Is_Browser (Runtime_Windows (Index)) and then not Runtime_Windows (Index).Closing
              and then (Heir = 0 or else Runtime_Windows (Index).Focused_At > Runtime_Windows (Heir).Focused_At)
            then
               Heir := Index;
            end if;
         end loop;
         if Heir = 0 then
            return;
         end if;
         for Runtime of Runtime_Windows loop
            if Runtime.Closing and then Is_Browser (Runtime) then
               for Tab of Runtime.Closed_Tabs loop
                  Handed.Append (Closed_Tab'(Kept => Tab.Kept, At_Place => Positive'Last));
               end loop;
               if Runtime.Split then
                  Hand_All (Runtime.Other.Model, Runtime.Other.Tabs, Runtime.Other.Active_Tab);
               end if;
               Hand_All (Runtime.Model, Runtime.Tabs, Runtime.Active_Tab);
            end if;
         end loop;
         for Tab of Handed loop
            if Natural (Runtime_Windows (Heir).Closed_Tabs.Length) >= Max_Closed_Tabs then
               Runtime_Windows (Heir).Closed_Tabs.Delete_First;
            end if;
            Runtime_Windows (Heir).Closed_Tabs.Append (Tab);
         end loop;
      end Hand_Over_Tabs;
   begin
      --  A released window leaves the vector, so its model (listing,
      --  thumbnails, history) is freed instead of kept until exit. Nothing
      --  holds a window by index across passes of the loop. Every window
      --  asked to close is marked first, so one released before another
      --  closing hands that one its settings to take only.
      for Runtime of Runtime_Windows loop
         Runtime.Closing := Runtime.Closing or else Asked_To_Close (Runtime);
      end loop;
      Hand_Over_Tabs;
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
