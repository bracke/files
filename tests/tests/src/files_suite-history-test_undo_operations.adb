with Files.Model.Jobs;
with Files.Operations.History.Testing;
with Files.Operations.Editing;
with Files.Operations.History;
with Files_Suite.Listings;
with Files.Operation_Results;
separate (Files_Suite.History)
   procedure Test_Undo_Operations (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Original : constant String := Join (Root, "orig.txt");
      Renamed  : constant String := Join (Root, "renamed.txt");
      Load     : Files.File_System.Directory_Load_Result;
      Model    : Files.Model.Window_Model;
      Result   : Files.Operation_Results.Operation_Result;
      Routed   : Files.Controller.Controller_Result;
   begin
      Reset_Root;
      Write_File (Original, "undo me");

      Load := Files_Suite.Listings.Load_Directory (Root, Settings);
      Files.Model.Initialize (Model, Root, Load.Items, Root);
      Files.Model.Jobs.Set_Background_Transfers (Model, True);
      Select_Name (Model, "orig.txt");
      Files.Model.Rename.Toggle (Model);
      Files.Model.Rename.Set_Text (Model, "renamed.txt");
      Result := Files.Operations.Editing.Commit_Rename (Model, Settings);
      Files_Suite.Support.Assert_Equal
        (Result.Status,
         Files.Operation_Results.Operation_Success,
         "rename commits before undo");
      Assert (Ada.Directories.Exists (Renamed), "rename produced the new name");
      Assert (not Ada.Directories.Exists (Original), "rename removed the old name");
      Assert (Files.Model.History.Undo_Available (Model), "undo is available after a rename");

      Routed := Files.Controller.Execute_Non_Settings_Command (Files.Commands.Undo_Command, Model, Settings);
      Result := Complete_Operation (Model, Settings, Routed.Operation);
      Files_Suite.Support.Assert_Equal
        (Result.Status,
         Files.Operation_Results.Operation_Success,
         "undo of a rename succeeds");
      Assert (Ada.Directories.Exists (Original), "undo restored the original name");
      Assert (not Ada.Directories.Exists (Renamed), "undo removed the renamed file");
      Assert (not Files.Model.History.Undo_Available (Model), "undo record is cleared after undo");

      Files.Operations.History.Testing.Clear_Undo (Model);
      Files.Model.Set_Error (Model, "error.directory.load");
      Result := Operation_Commands.Undo_Last (Model, Settings);
      Assert
        (Result.Status = Files.Operation_Results.Operation_Failed
         and then Files.Model.Last_Error_Key (Model) = "error.undo.failed",
         "a direct empty Undo replaces a stale diagnostic with its failure");
      Files.Model.Set_Error (Model, "error.directory.load");
      Result := Operation_Commands.Redo_Last (Model, Settings);
      Assert
        (Result.Status = Files.Operation_Results.Operation_Failed
         and then Files.Model.Last_Error_Key (Model) = "error.undo.failed",
         "a direct empty Redo replaces a stale diagnostic with its failure");
   end Test_Undo_Operations;
