with Files.Model.Jobs;
with Files.File_System.Trash.Testing;
with Files.Operations.Testing;
with Files_Suite.Listings;
with Files.Operation_Results;
with Files_Suite.Support.Guards;
with Files_Suite.Support.Models;
separate (Files_Suite.Trash)
   procedure Test_Restore_From_Trash (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings     : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Trash_Home   : constant String := Root & "_restore_xdg_data";
      Trash_File   : constant String := Join (Join (Trash_Home, "Trash"), "files");
      Trash_Info   : constant String := Join (Join (Trash_Home, "Trash"), "info");
      Source_Path  : constant String := Join (Root, "restore-me.txt");
      Load         : Files.File_System.Directory_Load_Result;
      Model        : Files.Model.Window_Model;
      Result       : Files.Controller.Controller_Result;
      Mutation     : Files.File_System.Mutation_Result;
      --  Restores what the test changes, on failure too.
      Environment  : Files_Suite.Support.Guards.Environment_Guard;
   begin
      Files_Suite.Support.Guards.Save (Environment, "XDG_DATA_HOME");
      Files_Suite.Support.Guards.Save (Environment, "HOME");
      Files_Suite.Support.Guards.Save (Environment, "FILES_TRASH_BACKEND");
      Reset_Root;
      Project_Tools.Files.Delete_Tree (Trash_Home);
      Ada.Environment_Variables.Clear ("FILES_TRASH_BACKEND");
      Ada.Environment_Variables.Set ("XDG_DATA_HOME", Trash_Home);
      Ada.Environment_Variables.Set ("FILES_TRASH_BACKEND", "xdg");

      Write_File (Source_Path, "payload");
      Mutation := Files.File_System.Trash.Testing.Move_To_Trash (Source_Path);
      Assert (Mutation.Success, "restore setup moves source file to trash");
      Assert (not Ada.Directories.Exists (Source_Path), "restore setup removes source file");
      Assert (Ada.Directories.Exists (Join (Trash_File, "restore-me.txt")), "restore setup stores trashed payload");
      Assert
        (Ada.Directories.Exists (Join (Trash_Info, "restore-me.txt.trashinfo")),
         "restore setup writes trashinfo sidecar");

      Load := Files_Suite.Listings.Load_Directory (Files.File_System.Trash.Trash_Files_Directory, Settings);
      Assert (Load.Success, "restore navigates into trash files directory");
      Files.Model.Initialize (Model, To_String (Load.Path), Load.Items, Root);
      Files.Operations.Testing.Settle_Current_Is_Trash (Model);
      --  As the window runs it: through its helper.
      Files.Model.Jobs.Set_Background_Transfers (Model, True);
      Assert (Files.Model.Current_Is_Trash (Model), "entering the trash settles that it is the trash");
      Assert
        (not Files.Model.Current_Is_Trash (Files_Suite.Support.Models.Sample_Model),
         "an ordinary directory is not the trash");
      Select_Name (Model, "restore-me.txt");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Selected_Count (Model), 1, "restore selects the trashed item");

      Result :=
        Files.Controller.Execute_Non_Settings_Command (Files.Commands.Restore_From_Trash_Command, Model, Settings);
      Result.Operation := Complete_Operation (Model, Settings, Result.Operation);
      Files_Suite.Support.Assert_Equal
        (Result.Operation.Status,
         Files.Operation_Results.Operation_Success,
         "restore command returns success");
      Assert (Ada.Directories.Exists (Source_Path), "restore returns the file to its original path");
      Assert
        (not Ada.Directories.Exists (Join (Trash_File, "restore-me.txt")),
         "restore removes the trashed payload");
      Assert
        (not Ada.Directories.Exists (Join (Trash_Info, "restore-me.txt.trashinfo")),
         "restore removes the trashinfo sidecar");

      Write_File (Source_Path, "permanent payload");
      Mutation := Files.File_System.Trash.Testing.Move_To_Trash (Source_Path);
      Assert (Mutation.Success, "permanent-delete setup moves source file to trash");
      Assert
        (Ada.Directories.Exists (Join (Trash_File, "restore-me.txt"))
         and then Ada.Directories.Exists
           (Join (Trash_Info, "restore-me.txt.trashinfo")),
         "permanent-delete setup creates a payload and sidecar");
      Load := Files_Suite.Listings.Load_Directory
        (Files.File_System.Trash.Trash_Files_Directory, Settings);
      Files.Model.Initialize (Model, To_String (Load.Path), Load.Items, Root);
      Files.Operations.Testing.Settle_Current_Is_Trash (Model);
      --  As the window runs it: through its helper.
      Files.Model.Jobs.Set_Background_Transfers (Model, True);
      Select_Name (Model, "restore-me.txt");
      Result :=
        Files.Controller.Execute_Non_Settings_Command
          (Files.Commands.Delete_Selected_Permanently_Command, Model, Settings);
      Result.Operation := Complete_Operation (Model, Settings, Result.Operation);
      Files_Suite.Support.Assert_Equal
        (Result.Operation.Status,
         Files.Operation_Results.Operation_Success,
         "permanent delete succeeds for a selected trash entry");
      Assert
        (not Ada.Directories.Exists (Join (Trash_File, "restore-me.txt"))
         and then not Ada.Directories.Exists
           (Join (Trash_Info, "restore-me.txt.trashinfo")),
         "permanent delete removes both the trash payload and its sidecar");

      Project_Tools.Files.Delete_Tree (Trash_Home);
   end Test_Restore_From_Trash;
