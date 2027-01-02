with Files.Items;
with Files.Model.Filtering;
with Files.Operation_Results;
with Files_Suite.Support.Models;
with Files.UI_Types;
separate (Files_Suite.Search)
   --  Find Empty Folders lists the folders that hold nothing at all, also in
   --  subfolders, and Find Broken Links the links whose target is not there.
   procedure Test_Find_Leftovers (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Dir      : constant String := Join (Root, "leftovers");
      Full     : constant String := Join (Dir, "full");
      Model    : Files.Model.Window_Model;
      Links    : Boolean;

      function Is_Listed (Name : String) return Boolean is
        (for some Index in 1 .. Files.Model.Visible_Count (Model) =>
           Ada.Strings.Unbounded.To_String
             (Files.Items.Directory_Item'(Files.Model.Visible_Item (Model, Index)).Name) = Name);

      procedure Run (Command : Files.Commands.Command_Id) is
         Routed : constant Files.Controller.Controller_Result :=
           Files.Controller.Execute_Non_Settings_Command (Command, Model, Settings);
      begin
         Files_Suite.Support.Assert_Equal
           (Complete_Operation (Model, Settings, Routed.Operation).Status,
            Files.Operation_Results.Operation_Success, "the search runs");
      end Run;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Join (Full, "empty inside"));
      Ada.Directories.Create_Path (Join (Dir, "empty"));
      Ada.Directories.Create_Path (Join (Dir, "hidden inside"));
      Write_Binary_File (Join (Full, "empty file"), "");
      Write_Binary_File (Join (Join (Dir, "hidden inside"), ".kept"), "x");
      Links := Files_Suite.Support.Disk.Create_Symlink (Join (Full, "empty file"), Join (Dir, "good link"));
      if Links then
         Links := Files_Suite.Support.Disk.Create_Symlink (Join (Dir, "nowhere"), Join (Full, "broken link"))
           and then Files_Suite.Support.Disk.Create_Symlink (Join (Full, "broken link"), Join (Dir, "link to it"))
           and then Files_Suite.Support.Disk.Create_Symlink (Join (Dir, "empty"), Join (Dir, "link to folder"));
      end if;
      if not Links then
         Files_Suite.Support.Disk.Link_Not_Made ("Test_Find_Leftovers");
      end if;

      Files_Suite.Support.Models.Open_Folder (Model, Dir, Settings);
      Run (Files.Commands.Find_Empty_Folders_Command);
      Assert (Files.Model.Filtering.Search_Results_Are_Active (Model), "they are shown as results");
      Assert (Is_Listed ("empty") and then Is_Listed ("empty inside"), "the empty folders, in subfolders too");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Visible_Count (Model), 2, "no file, no link, and no folder that holds a hidden file");

      if Links then
         Run (Files.Commands.Find_Broken_Links_Command);
         Assert (Is_Listed ("broken link") and then Is_Listed ("link to it"), "the links whose end is missing");
         Files_Suite.Support.Assert_Equal (Files.Model.Visible_Count (Model), 2, "and none that leads somewhere");
      end if;

      --  Typed, along with a word.
      Files_Suite.Support.Models.Run_Command (Files.Commands.Clear_Filter_Command, Model);
      Await_View (Model, Settings);
      Files.Model.Filtering.Set_Filter (Model, "inside is:empty");
      Assert
        (Files.Model.Filtering.Scope_To_Run (Model) in Files.UI_Types.Search_Names, "it asks for a search of names");
      Run (Files.Commands.Search_Recursive_Command);
      Files_Suite.Support.Assert_Equal (Files.Model.Visible_Count (Model), 1, "of the names looked for");
      Assert (Is_Listed ("empty inside"), "that are empty");
   end Test_Find_Leftovers;
