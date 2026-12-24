with Ada.Directories;
with Ada.Text_IO;
with Files.Input_Actions;
with Files.Model.Root_Selector;
with Files.Operations.Tree;
with Files.Settings.Path_References;
with Files_Suite.Support.Disk;
with Files_Suite.Support.Models;
separate (Files_Suite.Tree)
   --  Opening the drive menu takes out the favorites whose file or folder is
   --  gone, and only those: one that is still there stays, and so does one
   --  whose own folder is missing too (a drive not plugged in), which cannot
   --  be told to be gone for good.
   procedure Test_Gone_Favorites_Are_Forgotten (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      package Disk renames Files_Suite.Support.Disk;
      Model    : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Result   : Files.Interaction.Interaction_Result;
      Path     : constant String := Disk.Join (Disk.Root, "favorites.conf");
      Kept     : constant String := Disk.Join (Disk.Root, "kept.txt");
      Gone     : constant String := Disk.Join (Disk.Root, "gone.txt");
      Folder   : constant String := Disk.Join (Disk.Root, "gone-folder");
      Away     : constant String := Disk.Join (Disk.Join (Disk.Root, "unplugged"), "photo.jpg");

      Stick    : constant String := Disk.Join (Disk.Root, "stick");
      On_Stick : constant String := Disk.Join (Stick, "photos");

      procedure Touch (Name : String) is
         File : Ada.Text_IO.File_Type;
      begin
         Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Name);
         Ada.Text_IO.Close (File);
      end Touch;

      function Listed (Root : String) return Boolean is
      begin
         for Index in 1 .. Files.Model.Root_Selector.Count (Model) loop
            if Files.Model.Root_Selector.Path (Model, Index) = Root then
               return True;
            end if;
         end loop;
         return False;
      end Listed;

      function Starred (Item : String) return Boolean is
        (Files.Settings.Path_References.Is_Favorite (Settings, Item));
   begin
      Disk.Reset_Root;
      Touch (Kept);
      Touch (Gone);
      Ada.Directories.Create_Directory (Folder);
      Ada.Directories.Create_Directory (Stick);
      Files.Settings.Path_References.Toggle_Favorite_Path (Settings, On_Stick);
      Files.Settings.Path_References.Toggle_Favorite_Path (Settings, Kept);
      Files.Settings.Path_References.Toggle_Favorite_Path (Settings, Gone);
      Files.Settings.Path_References.Toggle_Favorite_Path (Settings, Folder);
      Files.Settings.Path_References.Toggle_Favorite_Path (Settings, Away);
      Assert (Starred (Kept) and then Starred (Gone) and then Starred (Folder) and then Starred (Away),
              "four favorites to begin with");
      Ada.Directories.Delete_File (Gone);
      Ada.Directories.Delete_Directory (Folder);

      Files.Interaction.Apply_Input_Action
        (Model, Settings, Path,
         (Kind => Files.Input_Actions.Command_Input_Action, Command => Files.Commands.Select_Drive_Command),
         Guikit.Input.No_Modifiers, Result);
      Assert (Files.Model.Root_Selector.Is_Open (Model), "the drive menu is open");
      Assert (not Starred (Gone), "a favorite file that was deleted is a favorite no longer");
      Assert (not Starred (Folder), "nor is a favorite folder that was deleted");
      Assert (Starred (Kept), "a favorite that is still there stays");
      Assert (Starred (Away), "a favorite whose own folder is missing too is not known to be gone, and stays");
      Assert (Starred (On_Stick), "nor is one in an empty folder, which may be a drive's mount point");
      if Ada.Directories.Exists ("/mnt") then
         Assert (not Files.Operations.Tree.Favorite_Is_Gone ("/mnt/files-suite-no-such-volume"),
                 "nor a volume's own folder where volumes are mounted");
      end if;
      Assert (Listed (Kept) and then not Listed (Gone) and then not Listed (Folder),
              "the menu lists what is left");
      Assert (Ada.Directories.Exists (Path), "the settings file is written without them");
   end Test_Gone_Favorites_Are_Forgotten;
