with Files.Operations.Tree;
with Files.Refresh;
with Files_Suite.Listings;
with Files.Model.Tree_Panel;
separate (Files_Suite.Transfer)
   procedure Test_Picker_Shows_New_Folders (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Made     : constant String := Join (Root, "made later");
      Also     : constant String := Join (Root, "made too");
      Load     : Files.File_System.Directory_Load_Result;
      Model    : Files.Model.Window_Model;
      Seeds    : Files.Folder_Tree.Entry_Seed_Vectors.Vector;

      --  The tree holds a node for Path.
      function Shows (Path : String) return Boolean is
        (for some Index in 1 .. Files.Model.Tree_Panel.Node_Count (Model) =>
           Files.Model.Tree_Panel.Node_Is_Attached (Model, Index)
           and then Files.Model.Tree_Panel.Node_Path (Model, Index) = Path);
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Join (Root, "first"));
      Load := Files_Suite.Listings.Load_Directory (Root, Settings);
      Files.Model.Initialize (Model, Root, Load.Items, Root);

      --  The tree as the picker leaves it: the folder expanded, read once.
      Seeds.Append
        (Files.Folder_Tree.Entry_Seed'(Path => To_Unbounded_String (Root), Name => To_Unbounded_String ("r")));
      Files.Model.Tree_Panel.Seed (Model, Seeds);
      Files.Operations.Tree.Load_Tree_Children (Model, Settings, 1);
      Files.Model.Tree_Panel.Set_Expanded (Model, 1, True);
      Assert (Shows (Join (Root, "first")) and then not Shows (Made), "the tree shows the folder as read");

      --  A folder made since: opening the picker again reads it.
      Ada.Directories.Create_Path (Made);
      Assert (not Shows (Made), "the tree does not know of it yet");
      Files.Operations.Tree.Reread_Open_Folders (Model, Settings);
      Assert (Shows (Made) and then Shows (Join (Root, "first")), "an open folder read again shows it");

      --  A folder made while the view shows the folder: its listing tells
      --  the tree, with no read of its own.
      Ada.Directories.Create_Path (Also);
      Load := Files_Suite.Listings.Load_Directory (Root, Settings);
      Files.Refresh.Reinstall_Listing (Model, Load.Items, Load.Signature, Show_Hidden => False);
      Assert (Shows (Also), "the folder's listing shows the new folder in the tree");
      Ada.Directories.Delete_Directory (Also);
      Load := Files_Suite.Listings.Load_Directory (Root, Settings);
      Files.Refresh.Reinstall_Listing (Model, Load.Items, Load.Signature, Show_Hidden => False);
      Assert (not Shows (Also) and then Shows (Made), "and a removed one leaves it");
   end Test_Picker_Shows_New_Folders;
