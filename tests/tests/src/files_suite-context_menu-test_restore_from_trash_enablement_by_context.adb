with Files.File_System.Trash.Testing;
with Files.Operations.Testing;
with Files_Suite.Listings;
with Files.File_System.Trash;
with Files.Commands.Status;
with Files.Commands.Context_Menus;
with Files.UI_Types;
with Files_Suite.Support.Guards;
with Files_Suite.Support.Disk;
with Files_Suite.Support.Models;
separate (Files_Suite.Context_Menu)
   procedure Test_Restore_From_Trash_Enablement_By_Context (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings    : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Result      : Files.Interaction.Interaction_Result;
      Trash_Home  : constant String := Files_Suite.Support.Disk.Root & "_restore_enable_xdg";
      Doomed      : constant String := Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "doomed.txt");
      --  Restores what the test changes, on failure too.
      Environment : Files_Suite.Support.Guards.Environment_Guard;
      Model       : Files.Model.Window_Model;
      Mutation    : Files.File_System.Mutation_Result;
      Load        : Files.File_System.Directory_Load_Result;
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

      --  A selected file in a normal directory: Restore From Trash is disabled.
      Files_Suite.Support.Disk.Write_File (Doomed, "payload");
      Model := Loaded_Model (Files_Suite.Support.Disk.Root);
      Files_Suite.Support.Models.Select_Name (Model, "doomed.txt");
      Open_Item_Context_Menu (Model, Settings, Result);
      Assert (not Menu_Offers (Model, Settings, Files.Commands.Restore_From_Trash_Command),
              "Restore From Trash is left out of a normal directory's menu");
      Assert (not Files.Commands.Status.Is_Enabled (Files.Commands.Restore_From_Trash_Command, Model),
              "Restore From Trash is disabled in a normal directory");

      --  After trashing and navigating into the trash files directory, a selected
      --  trashed item enables Restore From Trash.
      Mutation := Files.File_System.Trash.Testing.Move_To_Trash (Doomed);
      Assert (Mutation.Success, "the setup moves the file into the trash");
      Load := Files_Suite.Listings.Load_Directory (Files.File_System.Trash.Trash_Files_Directory, Settings);
      Files.Model.Initialize
        (Model, Ada.Strings.Unbounded.To_String (Load.Path), Load.Items, Files_Suite.Support.Disk.Root);
      Files.Operations.Testing.Settle_Current_Is_Trash (Model);
      Files_Suite.Support.Models.Select_Name (Model, "doomed.txt");
      Assert (Files.Model.Selection.Selected_Count (Model) > 0, "the trashed item is selected in the trash view");
      Assert (Files.Commands.Status.Is_Enabled (Files.Commands.Restore_From_Trash_Command, Model),
              "Restore From Trash is enabled with a selection inside the trash directory");

      --  The trash's own menus hold what works on trashed items and nothing
      --  that does not.
      Open_Item_Context_Menu (Model, Settings, Result);
      Assert (Menu_Offers (Model, Settings, Files.Commands.Restore_From_Trash_Command),
              "the trash's item menu lists Restore From Trash");
      Assert (Menu_Offers (Model, Settings, Files.Commands.Delete_Selected_Permanently_Command),
              "and Delete Permanently");
      Assert (not Menu_Offers (Model, Settings, Files.Commands.Rename_Selected_Items_Command)
              and then not Menu_Offers (Model, Settings, Files.Commands.Compress_Zip_Command)
              and then not Menu_Offers (Model, Settings, Files.Commands.Delete_Selected_Items_Command),
              "and leaves out rename, compress and move-to-trash, which do not work there");
      declare
         use type Files.Commands.Context_Menus.Context_Menu_Row_Kind;
         Rows : constant Files.Commands.Context_Menus.Context_Menu_Rows :=
           Files.Commands.Context_Menus.Context_Menu_Rows_For
             (Files.UI_Types.Context_Menu_Empty, Listed_Elsewhere => False, In_Trash => True);
      begin
         Assert
           (Rows.Rows (Rows.Count).Kind = Files.Commands.Context_Menus.Menu_Command
            and then Rows.Rows (Rows.Count).Command = Files.Commands.Empty_Trash_Command,
            "the trash's empty-area menu ends with Empty Trash");
         for Row in 1 .. Rows.Count loop
            Assert (Rows.Rows (Row).Command /= Files.Commands.Create_File_Command,
                    "and offers no new file");
         end loop;
      end;

      Project_Tools.Files.Delete_Tree (Trash_Home);
   end Test_Restore_From_Trash_Enablement_By_Context;
