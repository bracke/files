with Files.Item_Lists;
with Files.Model.Clipboard;
with Files.Model.Context_Menu;
with Files_Suite.Support.Disk;
with Files_Suite.Support.Models;
separate (Files_Suite.Context_Menu)
   procedure Test_Context_Menu_Open_And_Edit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Result   : Files.Interaction.Interaction_Result;
      Found    : Boolean;
   begin
      --  Open on a directory navigates into it.
      declare
         Dir   : constant String := Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "open-nav");
         Items : Files.Items.Item_Vectors.Vector;
         Model : Files.Model.Window_Model;
      begin
         Files_Suite.Support.Disk.Reset_Root;
         Ada.Directories.Create_Path (Dir);
         Files_Suite.Support.Disk.Write_File (Files_Suite.Support.Disk.Join (Dir, "inside.txt"));
         Items.Append
           (Files.Item_Lists.Make_Item
              (Files_Suite.Support.Disk.Root, "open-nav", Files.Types.Directory_Item, "inode/directory"));
         Files.Model.Initialize (Model, Files_Suite.Support.Disk.Root, Items, Files_Suite.Support.Disk.Root);
         Files.Model.Selection.Select_Visible (Model, 1);

         Open_Item_Context_Menu (Model, Settings, Result);
         Dispatch_Menu_Command
           (Model, Settings, "", Files.Commands.Open_Selected_Items_Command, Result, Found);
         Assert (Found, "the item menu offers the open command");
         Files_Suite.Support.Assert_Equal
           (Files.Model.Current_Path (Model),
            Dir,
            "opening a directory navigates into it");
         Assert (not Files.Model.Context_Menu.Is_Open (Model), "dispatching a menu row closes the menu");
      end;

      --  Rename, Cut, and Duplicate on a real file, each from a fresh model.
      declare
         Dir       : constant String := Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "edit-ops");
         Source    : constant String := Files_Suite.Support.Disk.Join (Dir, "report.txt");
         Copy_Path : constant String := Files_Suite.Support.Disk.Join (Dir, "report (copy).txt");
         Model     : Files.Model.Window_Model;
      begin
         Files_Suite.Support.Disk.Reset_Root;
         Ada.Directories.Create_Path (Dir);
         Files_Suite.Support.Disk.Write_File (Source, "payload");

         Model := Loaded_Model (Dir);
         Files_Suite.Support.Models.Select_Name (Model, "report.txt");
         Open_Item_Context_Menu (Model, Settings, Result);
         Dispatch_Menu_Command
           (Model, Settings, "", Files.Commands.Rename_Selected_Items_Command, Result, Found);
         Assert (Found, "the item menu offers the rename command");
         Assert (Files.Model.Rename.Is_Active (Model), "rename starts inline editing of the selection");

         Model := Loaded_Model (Dir);
         Files_Suite.Support.Models.Select_Name (Model, "report.txt");
         Open_Item_Context_Menu (Model, Settings, Result);
         Dispatch_Menu_Command
           (Model, Settings, "", Files.Commands.Cut_Selected_Items_Command, Result, Found);
         Assert (Found, "the item menu offers the cut command");
         Files_Suite.Support.Assert_Equal
           (Result.Command,
            Files.Commands.Cut_Selected_Items_Command,
            "the result echoes the cut command");
         Assert
           (Files.Model.Clipboard.Mode_Of (Model) = Files.Model.Clipboard_Cut,
            "cut records a cut clipboard intent");
         Assert (Files.Model.Clipboard.Has_Items (Model), "cut captures the selected item");

         Model := Loaded_Model (Dir);
         Files_Suite.Support.Models.Select_Name (Model, "report.txt");
         Open_Item_Context_Menu (Model, Settings, Result);
         Dispatch_Menu_Command
           (Model, Settings, "", Files.Commands.Duplicate_Selected_Command, Result, Found);
         Assert (Found, "the item menu offers the duplicate command");
         Finish_Helper (Model, Settings, "the duplicate");
         Assert (Ada.Directories.Exists (Source), "duplicate keeps the original file");
         Assert (Ada.Directories.Exists (Copy_Path), "duplicate writes a uniquely named copy");
      end;
   end Test_Context_Menu_Open_And_Edit;
