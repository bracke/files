with Files.Model.Jobs;
with Files.File_System.Trash.Testing;
with Files.Operations.Testing;
with Files_Suite.Listings;
with Files.Input_Actions;
with Files_Suite.Support.Guards;
with Files_Suite.Support.Disk;
with Files_Suite.Support.Models;
separate (Files_Suite.Context_Menu)
   procedure Test_Context_Menu_Trash_Lifecycle (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings    : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Result      : Files.Interaction.Interaction_Result;
      Found       : Boolean;
      Trash_Home  : constant String := Files_Suite.Support.Disk.Root & "_trash_xdg";
      Trash_File  : constant String :=
        Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Join (Trash_Home, "Trash"), "files");
      Doomed      : constant String := Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "doomed.txt");
      Restore_Src : constant String := Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "restore-me.txt");
      --  Restores what the test changes, on failure too.
      Environment : Files_Suite.Support.Guards.Environment_Guard;
      Model       : Files.Model.Window_Model;
   begin
      Files_Suite.Support.Guards.Save (Environment, "XDG_DATA_HOME");
      Files_Suite.Support.Guards.Save (Environment, "HOME");
      Files_Suite.Support.Guards.Save (Environment, "FILES_TRASH_BACKEND");

      Files_Suite.Support.Disk.Reset_Root;
      Project_Tools.Files.Delete_Tree (Trash_Home);
      Ada.Environment_Variables.Clear ("FILES_TRASH_BACKEND");
      Ada.Environment_Variables.Set ("XDG_DATA_HOME", Trash_Home);
      Ada.Environment_Variables.Set ("FILES_TRASH_BACKEND", "xdg");
      Ada.Environment_Variables.Set ("HOME", Trash_Home);

      --  Delete moves the item to trash and records an undoable action.
      Files_Suite.Support.Disk.Write_File (Doomed, "payload");
      Model := Loaded_Model (Files_Suite.Support.Disk.Root);
      --  Background transfers on, as in the window: each command starts
      --  its helper, which inherits the test's trash folders.
      Files.Model.Jobs.Set_Background_Transfers (Model, True);
      Files_Suite.Support.Models.Select_Name (Model, "doomed.txt");
      Open_Item_Context_Menu (Model, Settings, Result);
      Dispatch_Menu_Command
        (Model, Settings, "", Files.Commands.Delete_Selected_Items_Command, Result, Found);
      Assert (Found, "the item menu offers the delete command");
      Finish_Helper (Model, Settings, "the menu's Delete");
      Assert (not Ada.Directories.Exists (Doomed), "delete moves the item out of the directory");
      Assert (Files.Model.History.Undo_Available (Model), "delete records an undoable action");

      --  Undo has neither a context-menu row nor a keyboard shortcut, so it is
      --  driven through the reducer's command branch, the same entry the shell
      --  uses for menu-bar commands.
      declare
         Undo_Action : constant Files.Input_Actions.Input_Action :=
           (Kind    => Files.Input_Actions.Command_Input_Action,
            Command => Files.Commands.Undo_Command);
      begin
         Files.Interaction.Apply_Input_Action
           (Model, Settings, "", Undo_Action, Guikit.Input.No_Modifiers, Result);
      end;
      Finish_Helper (Model, Settings, "the Undo command");
      Assert (Ada.Directories.Exists (Doomed), "undo restores the trashed item to its original path");
      Assert (not Files.Model.History.Undo_Available (Model), "undo consumes the undoable action");
      --  Re-trashing would allocate a fresh trash location, so a restored trash
      --  action is undo-only and is never offered for redo.
      Assert (not Files.Model.History.Redo_Available (Model), "a restored-trash undo is not offered for redo");

      --  Restore From Trash, dispatched from the item menu while viewing trash.
      declare
         Mutation : Files.File_System.Mutation_Result;
         Load     : Files.File_System.Directory_Load_Result;
      begin
         Files_Suite.Support.Disk.Write_File (Restore_Src, "payload");
         Mutation := Files.File_System.Trash.Testing.Move_To_Trash (Restore_Src);
         Assert (Mutation.Success, "the restore setup moves a file into the trash");
         Assert
           (Ada.Directories.Exists (Files_Suite.Support.Disk.Join (Trash_File, "restore-me.txt")),
            "the restore setup stores the trashed payload");

         Load := Files_Suite.Listings.Load_Directory (Files.File_System.Trash.Trash_Files_Directory, Settings);
         Files.Model.Initialize
           (Model, Ada.Strings.Unbounded.To_String (Load.Path), Load.Items, Files_Suite.Support.Disk.Root);
         Files.Operations.Testing.Settle_Current_Is_Trash (Model);
         Files.Model.Jobs.Set_Background_Transfers (Model, True);
         Files_Suite.Support.Models.Select_Name (Model, "restore-me.txt");
         Open_Item_Context_Menu (Model, Settings, Result);
         Dispatch_Menu_Command
           (Model, Settings, "", Files.Commands.Restore_From_Trash_Command, Result, Found);
         Assert (Found, "the item menu offers the restore-from-trash command");
         Finish_Helper (Model, Settings, "the menu's Restore");
         Assert (Ada.Directories.Exists (Restore_Src), "restore returns the file to its original path");
         Assert
           (not Ada.Directories.Exists (Files_Suite.Support.Disk.Join (Trash_File, "restore-me.txt")),
            "restore removes the trashed payload");
      end;

      Project_Tools.Files.Delete_Tree (Trash_Home);
   end Test_Context_Menu_Trash_Lifecycle;
