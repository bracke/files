with Files.File_Types;
with Ada.Directories;
with Files.Model.Selection;
with Files.Operation_Results;
with Files.Operations.Navigation;
with Files_Suite.Support.Models;
separate (Files_Suite.Refresh)
   --  A folder shown in a window gets its empty subfolders marked by the
   --  background listing, whether or not it has images to make thumbnails of.
   procedure Test_Empty_Folders_Marked_In_Background (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model    : Files.Model.Window_Model;
      Step     : Files.Operation_Results.Operation_Result;
      pragma Unreferenced (Step);

      function Icon_Of (Name : String) return String is
      begin
         Select_Name (Model, Name);
         return To_String (Files.Model.Selection.Selected_Item (Model).Icon_Id);
      end Icon_Of;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Join (Root, "empty"));
      Ada.Directories.Create_Path (Join (Root, "full"));
      Write_Binary_File (Join (Join (Root, "full"), "a.txt"), "a");
      Write_Binary_File (Join (Root, ".one"), "a");
      Write_Binary_File (Join (Root, ".two"), "a");
      --  Opened inside a subfolder, then moved up: the load every view change makes.
      Files_Suite.Support.Models.Open_Folder (Model, Join (Root, "full"), Settings);
      Step := Files.Operations.Navigation.Navigate_Parent (Model, Settings);
      Files_Suite.Support.Assert_Equal (Files.Model.Current_Path (Model), Root, "the window moved to the folder");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Hidden_Item_Count (Model), 2, "hidden files are counted, though not shown");
      Assert (Files.Model.Refresh_Is_Owed (Model), "a folder with subfolders owes the background look inside them");
      --  The window's poll pays the debt.
      Files.Refresh.Resume_Owed (Model, Settings);
      Await_Scheduled_Read (Model, Settings, "empty folders");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Hidden_Item_Count (Model), 2, "read again in the background, they still are");
      Files_Suite.Support.Assert_Equal (Icon_Of ("empty"), "folder-empty", "the empty subfolder is shown as empty");
      Files_Suite.Support.Assert_Equal (Icon_Of ("full"), "folder", "the subfolder with a file keeps the folder icon");
      --  And the view draws it so: the icon the snapshot resolves for it is
      --  the empty folder's, not the plain folder a name it did not know
      --  fell back to.
      Assert
        (Files.File_Types."="
           (Files.File_Types.Resolve_Icon (Files.Types.Directory_Item, "inode/directory", Icon_Of ("empty")),
            Files.File_Types.Empty_Folder_Icon),
         "the empty subfolder's icon resolves to the empty folder picture");
      Assert
        (Files.File_Types."="
           (Files.File_Types.Resolve_Icon (Files.Types.Directory_Item, "inode/directory", Icon_Of ("full")),
            Files.File_Types.Folder_Icon),
         "the full one's to the folder picture");
   end Test_Empty_Folders_Marked_In_Background;
