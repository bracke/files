with Files.File_System.Git_Marks;
with Files.Jobs.Process;
with Files.Model.Jobs;
with Files.Operation_Results;
with Files.Operations;
with Files.Refresh.Testing;
with Files.Controller;
with Files_Suite.Support.Timing;
with Files.Types;
with Files_Suite.Listings;
separate (Files_Suite.Thumbnails)
   --  The background listing marks each item with its git state, read with
   --  versionlib: in a fresh repository, a new file and a folder holding one
   --  are untracked and a file an ignore rule matches is ignored; outside
   --  any repository nothing is marked.
   procedure Test_Git_Marks (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Types.Git_Mark;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Repo     : constant String := Join (Root, "repo");
      Git      : constant String := Join (Repo, ".git");

      function Mark_Of (Load : Files.File_System.Directory_Load_Result; Name : String) return Files.Types.Git_Mark is
      begin
         for Item of Load.Items loop
            if To_String (Item.Name) = Name then
               return Item.Git;
            end if;
         end loop;
         return Files.Types.No_Git_Mark;
      end Mark_Of;
   begin
      Reset_Root;
      --  An empty repository, as git init makes one.
      Ada.Directories.Create_Path (Join (Join (Git, "refs"), "heads"));
      Ada.Directories.Create_Path (Join (Git, "objects"));
      Write_File (Join (Git, "HEAD"), "ref: refs/heads/main" & ASCII.LF);
      Write_File (Join (Repo, ".gitignore"), "*.log" & ASCII.LF);
      Write_File (Join (Repo, "new.txt"), "text");
      Write_File (Join (Repo, "build.log"), "log");
      Ada.Directories.Create_Path (Join (Repo, "sub"));
      Write_File (Join (Join (Repo, "sub"), "inner.txt"), "text");
      Ada.Directories.Create_Path (Join (Root, "plain"));
      Write_File (Join (Join (Root, "plain"), "note.txt"), "text");
      declare
         Load  : constant Files.File_System.Directory_Load_Result :=
           Files_Suite.Listings.Load_Directory_Generating_Thumbnails (Repo, Settings);
         Plain : constant Files.File_System.Directory_Load_Result :=
           Files_Suite.Listings.Load_Directory_Generating_Thumbnails (Join (Root, "plain"), Settings);
         Inner : constant Files.File_System.Directory_Load_Result :=
           Files_Suite.Listings.Load_Directory_Generating_Thumbnails (Join (Repo, "sub"), Settings);
      begin
         Assert (Mark_Of (Load, "new.txt") = Files.Types.Git_Untracked, "a new file is untracked");
         Assert (Mark_Of (Load, "sub") = Files.Types.Git_Untracked, "a folder holding a new file is untracked");
         Assert (Mark_Of (Load, "build.log") = Files.Types.Git_Ignored, "an ignored file is ignored");
         Assert (Mark_Of (Inner, "inner.txt") = Files.Types.Git_Untracked,
                 "inside a new folder, its files are untracked too");
         Assert (Mark_Of (Plain, "note.txt") = Files.Types.No_Git_Mark, "outside a repository nothing is marked");
      end;

      --  A .git that holds no HEAD is no repository, and hides none above it.
      Ada.Directories.Create_Path (Join (Join (Root, "plain"), ".git"));
      Ada.Directories.Create_Path (Join (Join (Repo, "sub"), ".git"));
      Files_Suite.Support.Assert_Equal
        (Files.File_System.Git_Marks.State_Of (Join (Root, "plain")), "", "an empty .git is no repository");
      Assert (Files.File_System.Git_Marks.State_Of (Join (Repo, "sub")) /= "",
              "the repository above an empty .git is found");
      Assert
        (Mark_Of (Files_Suite.Listings.Load_Directory_Generating_Thumbnails (Join (Repo, "sub"), Settings),
                  "inner.txt") = Files.Types.Git_Untracked, "and marks what lies there");
      Ada.Directories.Delete_Directory (Join (Join (Repo, "sub"), ".git"));
      Ada.Directories.Create_Path (Join (Root, "broken"));
      Write_File (Join (Join (Root, "broken"), ".git"), "no git file");
      Assert
        (Files_Suite.Listings.Load_Directory_Generating_Thumbnails (Join (Root, "broken"), Settings).Success
         and then Files.File_System.Git_Marks.State_Of (Join (Root, "broken")) = "",
         "a folder whose .git makes no sense is listed, unmarked");

      --  A commit or an add writes the repository, not the folder: its state
      --  tells it, and the folder read again shows its marks.
      declare
         Inner  : constant String := Join (Repo, "sub");
         Before : constant String := Files.File_System.Git_Marks.State_Of (Inner);
         Model  : Files.Model.Window_Model;
         Outcome : Files.Operation_Results.Operation_Result;

         --  Take in the read under way, or owed; how many listings it showed.
         function Shown_By_The_Read return Natural is
            Installed : constant Natural := Files.Refresh.Testing.Listings_Installed;
            Shown     : Boolean;
         begin
            Files.Refresh.Resume_Owed (Model, Settings);
            for Attempt in Files_Suite.Support.Timing.Polling loop
               Shown := Files.Refresh.Advance (Model, Settings);
               exit when Shown or else not Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Model));
            end loop;
            return Files.Refresh.Testing.Listings_Installed - Installed;
         end Shown_By_The_Read;

         procedure Look is
            Started : constant Files.Operation_Results.Operation_Result :=
              Files.Operations.Refresh_If_Changed (Model, Settings);
            pragma Unreferenced (Started);
         begin
            null;
         end Look;
      begin
         Assert (Before /= "" and then Files.File_System.Git_Marks.State_Of (Join (Root, "plain")) = "",
                 "only a folder in a repository has its state");
         Outcome := Files.Operations.Start_At_Folder (Model, Settings, Inner, Root);
         pragma Unreferenced (Outcome);
         Files.Controller.Open_Window (Model);
         Assert (Files.Model.Refresh_Is_Owed (Model), "a folder in a repository is owed the read that marks it");
         Assert (Files.Model.Repository_State (Model) = Before, "the window notes the state it shows");
         Files_Suite.Support.Assert_Equal (Shown_By_The_Read, 1, "the owed read shows the marks");
         Assert (Files.Model.Visible_Item (Model, 1).Git = Files.Types.Git_Untracked, "the new file is marked");
         Look;
         Files_Suite.Support.Assert_Equal (Shown_By_The_Read, 0, "nothing moved: the folder is not shown again");
         Write_File (Join (Git, "index"), "written");
         Assert (Files.File_System.Git_Marks.State_Of (Inner) /= Before, "an index written is another state");
         Look;
         Files_Suite.Support.Assert_Equal (Shown_By_The_Read, 1, "the folder is read again for it");
      end;
   end Test_Git_Marks;
