with Guikit.Input;
with Files_Suite.Support.Models;
with Files.Model.Jobs;
with Files_Suite.Listings;
separate (Files_Suite.Transfer)
   procedure Test_Drop_Into_Tab_Folder (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Controller.Controller_Status;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Here     : constant String := Join (Root, "here");
      There    : constant String := Join (Root, "there");
      Load     : Files.File_System.Directory_Load_Result;
      Model    : Files.Model.Window_Model;
      Dropped  : Files.Controller.Controller_Result;
      Ctrl     : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Here);
      Ada.Directories.Create_Path (There);
      Write_File (Join (Here, "a.txt"), "AAA");
      Write_File (Join (Here, "b.txt"), "BBB");
      Load := Files_Suite.Listings.Load_Directory (Here, Settings);
      Files.Model.Initialize (Model, Here, Load.Items, Root);
      Files.Model.Jobs.Set_Background_Transfers (Model, True);

      --  Dropped on another tab: its folder, not an item, receives it.
      Select_Name (Model, "a.txt");
      Dropped := Files.Controller.Handle_Item_Drop
        (Model, Settings, 0, Guikit.Input.No_Modifiers, Destination => There);
      Assert (Dropped.Status = Files.Controller.Controller_Command_Executed, "a drop on a tab starts a move");
      Files_Suite.Support.Discard (Files_Suite.Support.Models.Finish_Paste (Model, Settings));
      Assert (Ada.Directories.Exists (Join (There, "a.txt")) and then not Ada.Directories.Exists (Join (Here, "a.txt")),
              "the file is moved into the tab's folder");

      --  Ctrl copies, as on a folder.
      Load := Files_Suite.Listings.Load_Directory (Here, Settings);
      Files.Model.Replace_Items (Model, Load.Items);
      Select_Name (Model, "b.txt");
      Ctrl (Guikit.Input.Control_Key) := True;
      Dropped := Files.Controller.Handle_Item_Drop (Model, Settings, 0, Ctrl, Destination => There);
      Files_Suite.Support.Discard (Files_Suite.Support.Models.Finish_Paste (Model, Settings));
      Assert (Ada.Directories.Exists (Join (There, "b.txt")) and then Ada.Directories.Exists (Join (Here, "b.txt")),
              "with Ctrl it is copied");

      --  Nothing selected, nothing dropped.
      Files.Model.Selection.Clear (Model);
      Dropped := Files.Controller.Handle_Item_Drop
        (Model, Settings, 0, Guikit.Input.No_Modifiers, Destination => There);
      Assert (Dropped.Status = Files.Controller.Controller_Ignored, "an empty selection drops nothing");
   end Test_Drop_Into_Tab_Folder;
