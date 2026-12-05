with Files.Controller.Testing;
with Files.Settings.Path_References.Testing;
with Files.Model.Jobs;
with Files.Operations.Editing;
with Files_Suite.Listings;
with Files.Preference_Types;
with Files.Operation_Results;
with Files.Settings.Path_References;
separate (Files_Suite.Operations)
   procedure Test_Labels_Forget_Deleted_And_Follow_Background (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Preference_Types.Color_Label;
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Gone     : constant String := Join (Root, "gone.txt");
      Folder   : constant String := Join (Root, "folder");
      Inner    : constant String := Join (Folder, "inner.txt");
      Kept     : constant String := Join (Root, "kept.txt");
      Renamed  : constant String := Join (Root, "renamed.txt");
      Model    : Files.Model.Window_Model;
      Load     : Files.File_System.Directory_Load_Result;
      Step     : Files.Operation_Results.Operation_Result;
      Followed : Boolean;

      function Mode (Background : Boolean) return String is
        (if Background then " (background)" else "");

      procedure Show_Root (Background : Boolean) is
      begin
         Load := Files_Suite.Listings.Load_Directory (Root, Settings);
         Files.Model.Initialize (Model, Root, Load.Items, Root);
         Files.Model.Jobs.Set_Background_Transfers (Model, True);
         Files.Model.Jobs.Set_Background_Transfers (Model, Background);
      end Show_Root;
   begin
      for Background in Boolean loop
         Reset_Root;
         Settings := Files.Settings.Default_Settings;
         Ada.Directories.Create_Path (Folder);
         Write_Binary_File (Gone, "x");
         Write_Binary_File (Inner, "y");
         Write_Binary_File (Kept, "z");
         Files.Settings.Path_References.Testing.Set_Label (Settings, Gone, Files.Preference_Types.Red);
         Files.Settings.Path_References.Testing.Set_Label (Settings, Inner, Files.Preference_Types.Blue);
         Files.Settings.Path_References.Testing.Set_Label (Settings, Kept, Files.Preference_Types.Green);
         Files.Settings.Path_References.Toggle_Favorite_Path (Settings, Folder);

         Show_Root (Background);
         Select_Name (Model, "gone.txt");
         Step := Complete_Operation
           (Model, Settings, Operation_Commands.Delete_Selected_Permanently (Model, Settings),
             Expect_Helper => Background);
         Files_Suite.Support.Assert_Equal
           (Step.Status,
            Files.Operation_Results.Operation_Success,
            "deleting the file permanently succeeds" & Mode (Background));
         Followed := Files.Controller.Testing.Follow_Path_Moves (Model, Settings, "");
         Assert (Followed, "deleting a labeled file changes the stored labels" & Mode (Background));
         Files_Suite.Support.Assert_Equal
           (Files.Settings.Path_References.Testing.Label_Of (Settings, Gone),
            Files.Preference_Types.No_Label,
            "a permanently deleted file's label is forgotten, others kept" & Mode (Background) & ": forgotten");
         Files_Suite.Support.Assert_Equal
           (Files.Settings.Path_References.Testing.Label_Of (Settings, Kept),
            Files.Preference_Types.Green,
            "a permanently deleted file's label is forgotten, others kept" & Mode (Background) & ": kept");

         Show_Root (Background);
         Select_Name (Model, "folder");
         Step := Complete_Operation
           (Model, Settings, Operation_Commands.Delete_Selected_Permanently (Model, Settings),
             Expect_Helper => Background);
         Files_Suite.Support.Assert_Equal
           (Step.Status,
            Files.Operation_Results.Operation_Success,
            "deleting the folder permanently succeeds" & Mode (Background));
         Followed := Files.Controller.Testing.Follow_Path_Moves (Model, Settings, "");
         Assert (Followed, "deleting a labeled folder changes the stored labels" & Mode (Background));
         Files_Suite.Support.Assert_Equal
           (Files.Settings.Path_References.Testing.Label_Of (Settings, Inner),
            Files.Preference_Types.No_Label,
            "deleting a folder forgets the labels inside it and its favorite" & Mode (Background) & ": inner label");
         Assert (not Files.Settings.Path_References.Is_Favorite (Settings, Folder),
                 "deleting a folder forgets the labels inside it and its favorite" & Mode (Background) & ": favorite");

         --  A rename in the window, then its Undo in the helper.
         Show_Root (False);
         Select_Name (Model, "kept.txt");
         Files.Model.Rename.Toggle (Model);
         Files.Model.Rename.Set_Text (Model, "renamed.txt");
         Step := Files.Operations.Editing.Commit_Rename (Model, Settings);
         Files_Suite.Support.Assert_Equal (Step.Status, Files.Operation_Results.Operation_Success,
                                           "the rename succeeds");
         Followed := Files.Controller.Testing.Follow_Path_Moves (Model, Settings, "");
         Assert (Followed, "the rename moves the stored label");
         Files_Suite.Support.Assert_Equal
           (Files.Settings.Path_References.Testing.Label_Of (Settings, Renamed),
            Files.Preference_Types.Green,
            "the label follows the rename");
         Files.Model.Jobs.Set_Background_Transfers (Model, Background);
         Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings),
           Expect_Helper => Background);
         Files_Suite.Support.Assert_Equal
           (Step.Status, Files.Operation_Results.Operation_Success, "undoing the rename succeeds" & Mode (Background));
         Followed := Files.Controller.Testing.Follow_Path_Moves (Model, Settings, "");
         Assert (Followed, "undoing the rename moves the stored label" & Mode (Background));
         Files_Suite.Support.Assert_Equal
           (Files.Settings.Path_References.Testing.Label_Of (Settings, Kept),
            Files.Preference_Types.Green,
            "Undo carries the label back" & Mode (Background) & ": original name labeled");
         Files_Suite.Support.Assert_Equal
           (Files.Settings.Path_References.Testing.Label_Of (Settings, Renamed),
            Files.Preference_Types.No_Label,
            "Undo carries the label back" & Mode (Background) & ": renamed name unlabeled");
      end loop;
   end Test_Labels_Forget_Deleted_And_Follow_Background;
