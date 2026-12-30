with Files_Suite.Support.Models;
with Files.Model.Jobs;
with Files.Model.Filtering;
with Files_Suite.Listings;
with Files.UI_Types;
with Files.Operation_Results;
with Files_Suite.Support.Guards;
separate (Files_Suite.Search)
   --  A search answers the query it was started for: what is typed in the
   --  field while it goes on neither ends it nor changes what it finds.
   procedure Test_Search_Input_Snapshot (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model : aliased Files.Model.Window_Model;
      Paste : Files_Suite.Support.Guards.Paste_Guard (Model'Access);
      pragma Unreferenced (Paste);
      Step : Files.Operation_Results.Operation_Result;
      Outcome : Files.Controller.Controller_Result;
   begin
      for Contents in Boolean loop
         for Stale in Boolean loop
            Reset_Root;
            Write_Binary_File (Join (Root, "alpha.txt"), "alpha bytes");
            Write_Binary_File (Join (Root, "beta.txt"), "beta bytes");
            Files_Suite.Support.Models.Open_Folder (Model, Root, Settings);
            Files.Model.Filtering.Set_Filter (Model, "alpha");
            Files.Model.Focus_Filter_Input (Model);
            Step := (if Contents then Operation_Commands.Run_Search (Model, Settings,
              Files.UI_Types.Search_Contents)
                     else Operation_Commands.Run_Search (Model, Settings, Files.UI_Types.Search_Names));
            Outcome := Files.Controller.Append_Focused_Text (Model, "x");
            Files_Suite.Support.Assert_Equal
              (Outcome.Status,
               Files.Controller.Controller_Text_Updated,
               "the field is typed in while the search goes on");
            Assert (Files.Model.Filtering.Search_Is_Running (Model), "which typing does not end");
            if Stale then
               Files.Model.Filtering.Set_Filter (Model, "beta");
            end if;
            Step := Complete_Operation (Model, Settings, Step);
            Files_Suite.Support.Assert_Equal
              (Step.Status,
               Files.Operation_Results.Operation_Success,
               "a search answers what it was started for: status");
            Assert (Files.Model.Filtering.Search_Results_Are_Active (Model)
                    and then Files.Model.Filtering.Search_Query (Model) = "alpha",
                    "a search answers what it was started for: its query");
            Files_Suite.Support.Assert_Equal
              (Files.Model.Item_Count (Model),
               1,
               "a search answers what it was started for: item count");
         end loop;
      end loop;
   end Test_Search_Input_Snapshot;
