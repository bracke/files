with Ada.Directories;
with Files.Application.Windows.Testing;
with Files.Commands;
with Files.Controller;
with Files.Model.Jobs;
with Files.Model.Recent;
with Files.Model.Tree_Panel;
with Files.Operations.Tree;
with Files.Settings.Path_References.Testing;
with Files.Settings.Storage.Testing;
with Files_Suite.Support.Disk;
with Files_Suite.Support.Models;
separate (Files_Suite.Interaction)
   --  A job runs on in the pane a split window has put away, and in a hidden
   --  tab; the event loop wakes for it; and closing the window ends the
   --  pane, writing what it had still to save. Full screen is the window's:
   --  it goes with the model shown.
   procedure Test_Put_Away_Panes_Go_On (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Files_Suite.Support.Disk;
      Settings              : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Path                  : constant String := Join (Root, "settings.conf");
      Shown, Other, Hidden  : Files.Model.Window_Model;
      Prompt, Finished      : Boolean;

      --  Model showing a folder of its own, duplicating the file in it.
      procedure Start (Model : out Files.Model.Window_Model; Name : String) is
         Folder  : constant String := Join (Root, Name);
      begin
         Ada.Directories.Create_Path (Folder);
         Write_File (Join (Folder, "one.txt"), "text");
         Files_Suite.Support.Models.Open_Folder (Model, Folder, Settings);
         Files.Model.Selection.Select_Visible (Model, 1);
         declare
            Started : constant Files.Controller.Controller_Result :=
              Files.Controller.Execute_Non_Settings_Command
                (Files.Commands.Duplicate_Selected_Command, Model, Settings);
            pragma Unreferenced (Started);
         begin
            Assert (Files.Model.Jobs.Foreground_Job_Is_Active (Model), Name & " duplicates in a helper");
         end;
      end Start;

      function Entries (Name : String) return Natural is
         Count  : Natural := 0;
         Search : Ada.Directories.Search_Type;
         Found  : Ada.Directories.Directory_Entry_Type;
      begin
         Ada.Directories.Start_Search
           (Search, Join (Root, Name), "*.txt", [Ada.Directories.Ordinary_File => True, others => False]);
         while Ada.Directories.More_Entries (Search) loop
            Ada.Directories.Get_Next_Entry (Search, Found);
            Count := Count + 1;
         end loop;
         Ada.Directories.End_Search (Search);
         return Count;
      end Entries;

      function Tree_Holds (Path : String) return Boolean is
        (for some Node in 1 .. Files.Model.Tree_Panel.Node_Count (Shown) =>
           Files.Model.Tree_Panel.Node_Path (Shown, Node) = Path);
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Join (Root, "shown"));
      Files_Suite.Support.Models.Open_Folder (Shown, Join (Root, "shown"), Settings);
      Start (Other, "other");
      Start (Hidden, "hidden");
      Files.Model.Defer_Held_Save (Other);
      declare
         Before : constant Natural := Files.Settings.Storage.Testing.Files_Written;
      begin
         Files.Application.Windows.Testing.Run_Put_Away_Jobs
           (Shown, Other, Hidden, Settings, Path, Prompt, Finished);
         Assert (Prompt, "the event loop wakes for a job in a pane put away");
         Assert (Finished, "a job in a pane put away, and in its hidden tab, runs to its end");
         Files_Suite.Support.Assert_Equal (Entries ("other"), 2, "the other pane's file is duplicated");
         Files_Suite.Support.Assert_Equal (Entries ("hidden"), 2, "the hidden tab's file is duplicated");
         Assert (Files.Settings.Storage.Testing.Files_Written > Before, "closing the window saves what the pane held");
      end;

      --  A favorite moved by a job put away: the shown pane's tree follows.
      declare
         Old_Path : constant String := Join (Root, "favorite");
         New_Path : constant String := Join (Root, "moved");
         Starred  : Files.Settings.Settings_Model := Settings;
      begin
         Ada.Directories.Create_Path (Old_Path);
         Ada.Directories.Create_Path (New_Path);
         Files.Settings.Path_References.Testing.Add_Favorite (Starred, Old_Path);
         Files_Suite.Support.Models.Open_Folder (Shown, Join (Root, "shown"), Starred);
         Files.Operations.Tree.Seed_Tree (Shown, Starred);
         Assert (Tree_Holds (Old_Path), "the tree lists the favorite");
         Files_Suite.Support.Models.Open_Folder (Hidden, Join (Root, "hidden"), Starred);
         Start (Other, "moving");
         Files.Model.Recent.Note_Path_Move (Other, Old_Path, New_Path);
         Files.Application.Windows.Testing.Run_Put_Away_Jobs
           (Shown, Other, Hidden, Starred, Path, Prompt, Finished);
         Assert (Finished and then Tree_Holds (New_Path) and then not Tree_Holds (Old_Path),
                 "the shown pane's tree lists a favorite where a job put away moved it");
      end;

      Files.Model.Set_Full_Screen (Shown, True);
      Files.Controller.Carry_Full_Screen (From => Shown, To => Other);
      Assert (Files.Model.Full_Screen (Other) and then not Files.Model.Full_Screen (Shown),
              "full screen goes with the model shown");
   end Test_Put_Away_Panes_Go_On;
