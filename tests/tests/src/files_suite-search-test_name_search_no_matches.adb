with Files.Preference_Types;
with Files.Commands;
with Files.Controller;
with Files.Model.Jobs;
with Files.Model.Filtering;
with Files_Suite.Listings;
with Files.UI_Types;
with Files.Operation_Results;
with Files_Suite.Support.Guards;
with Files.Interaction;
with Files.Interaction.Testing;
with Files.Model.Settings_Pane;
with Files.Overlays.Settings_Form;
with Files.Settings.Storage;
separate (Files_Suite.Search)
   --  A name search that finds nothing shows an empty answer with the same
   --  no-matches notice a content search gives, in a helper too.
   procedure Test_Name_Search_No_Matches (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model    : aliased Files.Model.Window_Model;
      Paste : Files_Suite.Support.Guards.Paste_Guard (Model'Access);
      pragma Unreferenced (Paste);
      Load     : Files.File_System.Directory_Load_Result;
      Step     : Files.Operation_Results.Operation_Result;
   begin
      Reset_Root;
      Ada.Directories.Create_Directory (Join (Root, "nested"));
      Write_Binary_File (Join (Root, "present.txt"), "bytes");
      Write_Binary_File (Join (Join (Root, "nested"), "also-present.txt"), "bytes");
      for Background in Boolean loop
         Load := Files_Suite.Listings.Load_Directory (Root, Settings);
         Files.Model.Initialize (Model, Root, Load.Items, Root);
         Files.Model.Filtering.Set_Filter (Model, "absent");
         Files.Model.Jobs.Set_Background_Transfers (Model, Background);
         Step := Complete_Operation
           (Model, Settings, Operation_Commands.Run_Search (Model, Settings, Files.UI_Types.Search_Names));
         Assert (Step.Status = Files.Operation_Results.Operation_Success
                 and then Files.Model.Filtering.Search_Results_Are_Active (Model)
                 and then Files.Model.Item_Count (Model) = 0,
                 "a name search with no match shows an empty answer, background " & Background'Image);
         Files_Suite.Support.Assert_Equal
           (Files.Model.Last_Error_Key (Model), "search.no_matches",
            "with the no-matches notice, background " & Background'Image);
      end loop;

      --  A settings change saved over the results (a column shown) leaves
      --  their notice: the results it is about are still on screen.
      Files.Model.Set_View_Mode (Model, Files.Preference_Types.Details);
      declare
         Outcome : constant Files.Controller.Controller_Result :=
           Files.Controller.Complete_Settings_Command
             (Files.Controller.Execute_Non_Settings_Command
                (Files.Commands.Toggle_Column_Size_Command, Model, Settings),
              Model, Settings, Join (Root, "settings.conf"));
      begin
         Assert (Outcome.Operation.Status = Files.Operation_Results.Operation_Success
                 and then Files.Model.Filtering.Search_Results_Are_Active (Model),
                 "the column toggle is saved and the results stay");
         Files_Suite.Support.Assert_Equal
           (Files.Model.Last_Error_Key (Model), "search.no_matches", "and so does the notice about them");
      end;

      --  So does a settings pane's save over them.
      declare
         use type Files.Preference_Types.View_Mode;
         Result : Files.Interaction.Interaction_Result;
         Edited : Files.Settings.Settings_Draft;
      begin
         Files.Interaction.Testing.Execute_Command
           (Model, Settings, Join (Root, "settings.conf"), Files.Commands.Toggle_Settings_Pane_Command,
            Result => Result);
         Assert (Files.Model.Settings_Pane.Is_Open (Model), "the settings pane opens over the results");
         Edited := Files.Model.Settings_Pane.Draft_Of (Model);
         Edited.Scalars (Files.Settings.Default_View_Mode_Setting) := To_Unbounded_String ("details");
         Files.Overlays.Settings_Form.Set_Draft (Model, Edited);
         Files.Interaction.Testing.Execute_Command
           (Model, Settings, Join (Root, "settings.conf"), Files.Commands.Save_Settings_Command, Result => Result);
         Assert (Files.Settings.Storage.Load_File (Join (Root, "settings.conf")).Settings.Default_View
                   = Files.Preference_Types.Details
                 and then Files.Model.Filtering.Search_Results_Are_Active (Model),
                 "the pane's save is written and the results stay");
         Files_Suite.Support.Assert_Equal
           (Files.Model.Last_Error_Key (Model), "search.no_matches", "and the pane's save keeps the notice too");
      end;
   end Test_Name_Search_No_Matches;
