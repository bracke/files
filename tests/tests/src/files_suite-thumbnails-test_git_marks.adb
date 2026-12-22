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
   end Test_Git_Marks;
