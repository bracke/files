with Files.Model.Jobs;
with Files_Suite.Support.Disk;
with Files_Suite.Support.Models;
separate (Files_Suite.Context_Menu)
   procedure Test_Sequence_Rename_Then_Undo (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Result   : Files.Interaction.Interaction_Result;
      Found    : Boolean;
      Dir      : constant String := Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "rename-seq");
      Source   : constant String := Files_Suite.Support.Disk.Join (Dir, "report.txt");
      Renamed  : constant String := Files_Suite.Support.Disk.Join (Dir, "summary.txt");
      Model    : Files.Model.Window_Model;
   begin
      Files_Suite.Support.Disk.Reset_Root;
      Ada.Directories.Create_Path (Dir);
      Files_Suite.Support.Disk.Write_File (Source, "payload");
      Model := Loaded_Model (Dir);
      --  Background transfers on, as in the window: the rename runs in the
      --  window, its Undo on a helper.
      Files.Model.Jobs.Set_Background_Transfers (Model, True);

      --  Step 1: select and start rename from the item menu.
      Files_Suite.Support.Models.Select_Name (Model, "report.txt");
      Open_Item_Context_Menu (Model, Settings, Result);
      Dispatch_Menu_Command
        (Model, Settings, "", Files.Commands.Rename_Selected_Items_Command, Result, Found);
      Assert (Found, "the item menu offers the rename command");
      Assert (Files.Model.Rename.Is_Active (Model), "rename starts inline editing");

      --  Step 2: set the new name and commit through the real Enter key seam.
      Files.Model.Rename.Set_Text (Model, "summary.txt");
      Commit_Focused_Text (Model, Settings);
      Assert (Ada.Directories.Exists (Renamed), "committing the rename writes the new name");
      Assert (not Ada.Directories.Exists (Source), "committing the rename removes the old name");
      Assert (not Files.Model.Rename.Is_Active (Model), "committing the rename ends inline editing");
      Assert (Files.Model.History.Undo_Available (Model), "the rename records an undoable action");

      --  Step 3: undo through the reducer command branch restores the original.
      Dispatch_Command (Model, Settings, Files.Commands.Undo_Command, Result);
      Finish_Helper (Model, Settings, "the Undo command");
      Assert (Ada.Directories.Exists (Source), "undo restores the original name");
      Assert (not Ada.Directories.Exists (Renamed), "undo removes the renamed file");
      Assert (not Files.Model.History.Undo_Available (Model), "undo consumes the undoable action");
   end Test_Sequence_Rename_Then_Undo;
