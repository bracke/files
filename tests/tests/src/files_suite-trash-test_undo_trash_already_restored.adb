with Files.Model.Jobs;
with Files_Suite.Listings;
with Files.Operation_Results;
with Files_Suite.Support.Guards;
separate (Files_Suite.Trash)
   --  Undoing a trash whose item is already back where it was (restored by
   --  hand, or by an undo a crash cut short before it recorded the step)
   --  finds it there by its identity and succeeds.
   procedure Test_Undo_Trash_Already_Restored (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Trash_Home  : constant String := Root & "_undo_restored_xdg";
      Settings    : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Item        : constant String := Join (Root, "kept.txt");
      Model       : Files.Model.Window_Model;
      Result      : Files.Operation_Results.Operation_Result;
      Environment : Files_Suite.Support.Guards.Environment_Guard;
   begin
      Files_Suite.Support.Guards.Save (Environment, "XDG_DATA_HOME");
      Files_Suite.Support.Guards.Save (Environment, "FILES_TRASH_BACKEND");
      Reset_Root;
      Project_Tools.Files.Delete_Tree (Trash_Home);
      Ada.Environment_Variables.Set ("XDG_DATA_HOME", Trash_Home);
      Ada.Environment_Variables.Set ("FILES_TRASH_BACKEND", "xdg");
      Write_File (Item, "kept");
      Files.Model.Initialize (Model, Root, Files_Suite.Listings.Load_Directory (Root, Settings).Items, Root);
      Files.Model.Jobs.Set_Background_Transfers (Model, True);
      Select_Name (Model, "kept.txt");
      Files_Suite.Support.Discard
        (Complete_Operation (Model, Settings, Operation_Commands.Delete_Selected (Model, Settings)));
      Assert (not Ada.Directories.Exists (Item), "the item is trashed");
      Assert (Files.File_System.Trash.Restore_From_Trash
                (Join (Files.File_System.Trash.Trash_Files_Directory, "kept.txt")).Success,
              "and put back by hand");
      Result := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings));
      Files_Suite.Support.Assert_Equal
        (Result.Status, Files.Operation_Results.Operation_Success, "undo finds the item already back");
      Assert (File_Has_Bytes (Item, "kept"), "it is where it was");
      Project_Tools.Files.Delete_Tree (Trash_Home);
      Reset_Root;
   end Test_Undo_Trash_Already_Restored;
