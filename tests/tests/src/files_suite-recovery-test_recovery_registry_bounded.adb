with Ada.Containers.Indefinite_Ordered_Sets;
with Files.File_System.Recovery_Registry;
with Files_Suite.Support.Guards;
separate (Files_Suite.Recovery)
   procedure Test_Recovery_Registry_Bounded (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  The suite's main program always sets FILES_TEST_TEMP; a run without it
      --  gets a scratch one beside Root (set below), never the user's own
      --  recovery registry.
      Test_Temp : constant String := Ada.Environment_Variables.Value ("FILES_TEST_TEMP", Root & "_temp");
      --  Restores what the test changes, on failure too.
      Environment : Files_Suite.Support.Guards.Environment_Guard;
      Registry : constant String :=
        Join (Join (Join (Test_Temp, "data"), "files"), "recovery-index");
      Victim   : constant String := Join (Root, "created.txt");
      Stale    : constant String := Join (Registry, ".files-recovery-9999");

      package Name_Sets is new Ada.Containers.Indefinite_Ordered_Sets (String);

      --  The registry's records by name. The delete's own sweep may reclaim a
      --  stale record another test left, so what is compared is whether this
      --  delete left a record of its own, not how many there are.
      function Record_Names return Name_Sets.Set is
         Search : Ada.Directories.Search_Type;
         Item   : Ada.Directories.Directory_Entry_Type;
         Names  : Name_Sets.Set;
      begin
         if not Ada.Directories.Exists (Registry) then
            return Names;
         end if;
         Ada.Directories.Start_Search
           (Search, Registry, ".files-recovery-*", [Ada.Directories.Directory => True, others => False]);
         while Ada.Directories.More_Entries (Search) loop
            Ada.Directories.Get_Next_Entry (Search, Item);
            Names.Include (Ada.Directories.Simple_Name (Item));
         end loop;
         Ada.Directories.End_Search (Search);
         return Names;
      end Record_Names;

      Before : Name_Sets.Set;
   begin
      if not Ada.Environment_Variables.Exists ("FILES_TEST_TEMP") then
         Files_Suite.Support.Guards.Save (Environment, "FILES_TEST_TEMP");
         Ada.Environment_Variables.Set ("FILES_TEST_TEMP", Test_Temp);
      end if;
      Reset_Root;
      Write_Binary_File (Victim, "created");
      Before := Record_Names;
      Assert
        (Files.File_System.Delete_Created_Entry
           (Victim, Files.File_Identities.Token (Victim), Files.File_System.Tree_Revision (Victim)).Success,
         "a verified delete of a created entry succeeds");
      Assert (not Ada.Directories.Exists (Victim), "the created entry is gone");
      declare
         Left : constant Name_Sets.Set := Name_Sets.Difference (Record_Names, Before);
      begin
         Assert (Left.Is_Empty,
                 "a verified delete unregisters the backup it preserved instead of leaking a record:"
                 & Left.Length'Image & " new");
      end;

      --  A rollback deletes against the revision captured when the copy was
      --  published: a file added to it since keeps the whole tree.
      Ada.Directories.Create_Path (Join (Root, "published-copy"));
      Write_Binary_File (Join (Join (Root, "published-copy"), "copied.txt"), "copied");
      declare
         Copy     : constant String := Join (Root, "published-copy");
         Identity : constant String := Files.File_Identities.Token (Copy);
         Revision : constant String := Files.File_System.Tree_Revision (Copy);
      begin
         Write_Binary_File (Join (Copy, "added-since.txt"), "someone else's");
         Assert (not Files.File_System.Delete_Created_Entry (Copy, Identity, Revision).Success,
                 "a copy changed since it was published is not rolled back");
         Assert (Ada.Directories.Exists (Join (Copy, "added-since.txt")), "the file added since is kept");
         Assert (Files.File_System.Delete_Created_Entry
                   (Copy, Identity, Files.File_System.Tree_Revision (Copy)).Success,
                 "the same copy at its current revision is deleted");
      end;

      --  A record whose stage is gone (as leaked by older builds) is reclaimed
      --  by the registry sweep rather than accumulating forever.
      if not Ada.Directories.Exists (Stale) then
         Ada.Directories.Create_Path (Stale);
         declare
            Leaked : constant String := Join (Join (Root, ".files-recovery-404"), "payload");
            File   : Ada.Streams.Stream_IO.File_Type;
         begin
            Ada.Streams.Stream_IO.Create (File, Ada.Streams.Stream_IO.Out_File, Join (Stale, "record"));
            String'Output (Ada.Streams.Stream_IO.Stream (File), "files-recovery-registry-v1");
            String'Output (Ada.Streams.Stream_IO.Stream (File), Leaked);
            String'Output (Ada.Streams.Stream_IO.Stream (File), "");
            Ada.Streams.Stream_IO.Close (File);
         end;
      end if;
      Files.File_System.Recovery_Registry.Sweep_Recovery_Registry;
      Assert (not Ada.Directories.Exists (Stale),
              "a registry record whose stage no longer exists is reclaimed");

      --  Reused stage names left many records for one payload; the sweep keeps one.
      declare
         Stage  : constant String := Join (Root, ".files-recovery-77");
         Shared : constant String := Join (Stage, "payload");
         Copies : constant array (1 .. 2) of String (1 .. 4) := ["9997", "9998"];
         Left   : Natural := 0;
      begin
         Ada.Directories.Create_Path (Stage);
         for Copy of Copies loop
            declare
               Dir  : constant String := Join (Registry, ".files-recovery-" & Copy);
               File : Ada.Streams.Stream_IO.File_Type;
            begin
               Ada.Directories.Create_Path (Dir);
               Ada.Streams.Stream_IO.Create (File, Ada.Streams.Stream_IO.Out_File, Join (Dir, "record"));
               String'Output (Ada.Streams.Stream_IO.Stream (File), "files-recovery-registry-v1");
               String'Output (Ada.Streams.Stream_IO.Stream (File), Shared);
               String'Output (Ada.Streams.Stream_IO.Stream (File), "");
               Ada.Streams.Stream_IO.Close (File);
            end;
         end loop;
         Files.File_System.Recovery_Registry.Sweep_Recovery_Registry;
         for Copy of Copies loop
            if Ada.Directories.Exists (Join (Registry, ".files-recovery-" & Copy)) then
               Left := Left + 1;
            end if;
         end loop;
         Files_Suite.Support.Assert_Equal (Left, 1, "duplicate records for one payload collapse to a single record");
      end;
   end Test_Recovery_Registry_Bounded;
