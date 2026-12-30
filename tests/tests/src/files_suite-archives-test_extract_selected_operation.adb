with Files.Model.Jobs;
with Files.Job_Drivers.Operation.Testing;
with Files.Jobs.Process;
with Files_Suite.Support.Timing;
with Files_Suite.Support.Models;
with Files.Operations.Archives.Extraction.Testing;
with Files_Suite.Listings;
with Files.IO.Durability.Testing;
with Hostkit.Fs;
with Files.Operation_Results;
with Ada.Unchecked_Deallocation;
with Files.Commands.Status;
separate (Files_Suite.Archives)
   procedure Test_Extract_Selected_Operation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Zlib.Status_Code;
      Settings        : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Dir             : constant String := Join (Root, "extract");
      Source_Report   : constant String := Join (Dir, "report.txt");
      Source_Notes    : constant String := Join (Dir, "notes.txt");
      Archive_Path    : constant String := Join (Dir, "bundle.zip");
      Dest_Dir        : constant String := Join (Dir, "bundle");
      Out_Report      : constant String := Join (Dest_Dir, "report.txt");
      Out_Notes       : constant String := Join (Dest_Dir, "notes.txt");
      Report_Payload  : constant String := "first extraction payload";
      Notes_Payload   : constant String := "second extraction payload";
      Inputs          : Zlib.Text_Array (1 .. 2);
      Names           : Zlib.Text_Array (1 .. 2);
      Build_Status    : Zlib.Status_Code;
      Load            : Files.File_System.Directory_Load_Result;
      Model           : Files.Model.Window_Model;
      Routed          : Files.Controller.Controller_Result;
      Catalogue       : Zlib.Archive_Entry_Array (1 .. 2);

      --  Rename an entry of a ZIP archive in Dir in the archive's own bytes,
      --  to a name as long that the writer would refuse.
      procedure Rename_Entry (Archive, From, To : String) is
         Bytes   : String := Project_Tools.Files.Read_Raw_File (Join (Dir, Archive));
         Renamed : Natural := 0;
      begin
         for I in Bytes'First .. Bytes'Last - From'Length + 1 loop
            if Bytes (I .. I + From'Length - 1) = From then
               Bytes (I .. I + From'Length - 1) := To;
               Renamed := Renamed + 1;
            end if;
         end loop;
         Assert (Renamed = 2, "the name is renamed in both headers");
         Write_Binary_File (Join (Dir, Archive), Bytes);
      end Rename_Entry;

      --  Whether Dir holds no private copy stage (Files.Protocol_Names.Work_Stage_Prefix).
      function No_Stage_Left return Boolean is
         Search : Ada.Directories.Search_Type;
         Found  : Ada.Directories.Directory_Entry_Type;
         Clean  : Boolean := True;
      begin
         Ada.Directories.Start_Search (Search, Dir, Files.Protocol_Names.Work_Stage_Prefix & "*");
         while Ada.Directories.More_Entries (Search) loop
            Ada.Directories.Get_Next_Entry (Search, Found);
            Clean := False;
         end loop;
         Ada.Directories.End_Search (Search);
         return Clean;
      end No_Stage_Left;
   begin
      Reset_Root;

      Catalogue (1).Name := To_Unbounded_String ("report.txt");
      Catalogue (1).Uncompressed_Size := 10;
      Catalogue (1).Compressed_Size := 10;
      Catalogue (2).Name := To_Unbounded_String ("notes.txt");
      Catalogue (2).Uncompressed_Size := 20;
      Catalogue (2).Compressed_Size := 20;
      Assert
        (Files.Operations.Archives.Extraction.Extraction_Is_Within_Limits
           (Catalogue, 1_000, True, 100, True),
         "a small archive fits within known destination resources");
      --  The names are checked once, by First_Unextractable_At; the limits
      --  are resources alone.
      Catalogue (1).Name := To_Unbounded_String ("../report.txt");
      Files_Suite.Support.Assert_Equal
        (Files.Operations.Archives.Extraction.First_Unextractable_At (Catalogue, ""), "../report.txt",
         "archive traversal names are rejected before extraction");
      Assert
        (Files.Operations.Archives.Extraction.Extraction_Is_Within_Limits
           (Catalogue, 1_000, True, 100, True),
         "the resource limits leave names to the name check");
      Catalogue (1).Name := To_Unbounded_String ("report.txt");
      Catalogue (2).Name := To_Unbounded_String ("report.txt");
      Files_Suite.Support.Assert_Equal
        (Files.Operations.Archives.Extraction.First_Unextractable_At (Catalogue, ""), "report.txt",
         "duplicate archive names are rejected before extraction");
      Catalogue (1).Name := To_Unbounded_String ("docs/");
      Catalogue (2).Name := To_Unbounded_String ("docs/");
      Files_Suite.Support.Assert_Equal
        (Files.Operations.Archives.Extraction.First_Unextractable_At (Catalogue, ""), "",
         "a repeated directory entry does not block extraction");
      Assert
        (Files.Operations.Archives.Extraction.Extraction_Is_Within_Limits
           (Catalogue, 1_000, True, 100, True),
         "nor do the limits");
      Catalogue (1).Name := To_Unbounded_String ("report.txt");
      Catalogue (2).Name := To_Unbounded_String ("notes.txt");
      Assert
        (not Files.Operations.Archives.Extraction.Extraction_Is_Within_Limits
           (Catalogue, 25, True, 100, True),
         "archive extraction preserves free-space headroom");
      Assert
        (not Files.Operations.Archives.Extraction.Extraction_Is_Within_Limits
           (Catalogue, 1_000, True, 1, True),
         "archive extraction cannot exhaust destination inodes");
      Catalogue (1).Uncompressed_Size := Interfaces.Unsigned_64'Last;
      Catalogue (2).Uncompressed_Size := 1;
      Assert
        (not Files.Operations.Archives.Extraction.Extraction_Is_Within_Limits
           (Catalogue, 0, False, 0, False),
         "overflowing archive totals are rejected before extraction");
      Catalogue (1).Uncompressed_Size := 1;
      Catalogue (1).Compressed_Size := Interfaces.Unsigned_64'Last;
      Catalogue (2).Uncompressed_Size := 1;
      Catalogue (2).Compressed_Size := 0;
      Assert
        (Files.Operations.Archives.Extraction.Extraction_Is_Within_Limits
           (Catalogue, 1_000, True, 100, True),
         "expansion-limit arithmetic saturates instead of overflowing");

      --  Each resource cap refuses an archive just past it and accepts one
      --  at it, so it is the cap that decides and not some other check.
      declare
         use type Interfaces.Unsigned_64;
         type Catalogue_Access is access Zlib.Archive_Entry_Array;
         GiB    : constant Interfaces.Unsigned_64 := 1024 * 1024 * 1024;
         Plenty : constant Long_Long_Integer := Long_Long_Integer'Last / 2;
         One    : Zlib.Archive_Entry_Array (1 .. 1);

         function Fits (Entries : Zlib.Archive_Entry_Array; Space_Known : Boolean := True) return Boolean is
           (Files.Operations.Archives.Extraction.Extraction_Is_Within_Limits
              (Entries, (if Space_Known then Plenty else 0), Space_Known, Plenty, True));

         procedure Free is new Ada.Unchecked_Deallocation (Zlib.Archive_Entry_Array, Catalogue_Access);

         --  Count small entries, each named in Name_Bytes bytes.
         procedure Expect (Count : Positive; Name_Bytes : Positive; Accepted : Boolean; What : String) is
            Entries : Catalogue_Access := new Zlib.Archive_Entry_Array (1 .. Count);
         begin
            for Index in Entries'Range loop
               declare
                  Number : constant String := Ada.Strings.Fixed.Trim (Index'Image, Ada.Strings.Left);
               begin
                  Entries (Index).Name :=
                    To_Unbounded_String
                      (Number & "-" & (1 .. Integer'Max (1, Name_Bytes - Number'Length - 1) => 'a'));
                  Entries (Index).Uncompressed_Size := 1;
                  Entries (Index).Compressed_Size := 1;
               end;
            end loop;
            Assert (Fits (Entries.all) = Accepted, What);
            Free (Entries);
         exception
            when others =>
               Free (Entries);
               raise;
         end Expect;
      begin
         --  Expansion: 4 GiB plus 10,000 times what is compressed.
         One (1).Name := To_Unbounded_String ("bomb.bin");
         One (1).Compressed_Size := 1;
         One (1).Uncompressed_Size := 4 * GiB + 10_000;
         Assert (Fits (One), "a member expanding to exactly the expansion limit is accepted");
         One (1).Uncompressed_Size := 4 * GiB + 10_001;
         Assert (not Fits (One), "a member expanding one byte past the expansion limit is refused");

         --  Unknown free space: at most 256 GiB, however well it compresses.
         One (1).Compressed_Size := 1024 * GiB;
         One (1).Uncompressed_Size := 256 * GiB;
         Assert (Fits (One, Space_Known => False), "256 GiB is accepted where free space is unknown");
         One (1).Uncompressed_Size := 256 * GiB + 1;
         Assert (not Fits (One, Space_Known => False), "more than 256 GiB is refused where free space is unknown");

         --  At most 100,000 entries.
         Expect (100_000, 1, True, "100,000 entries are accepted");
         Expect (100_001, 1, False, "100,001 entries are refused");

         --  At most 64 MiB of entry names in all.
         Expect (1_000, 64 * 1024, True, "62.5 MiB of names are accepted");
         Expect (1_100, 64 * 1024, False, "more than 64 MiB of names are refused");
      end;

      --  Name checks, per destination: every unsafe shape is refused, a
      --  DOS-rules volume refuses names Windows cannot store, and on a
      --  case-insensitive one names differing only in case collide.
      declare
         One : Zlib.Archive_Entry_Array (1 .. 1);
         function Extractable (Name : String; Dos : Boolean := False; Folded : Boolean := False) return Boolean is
         begin
            One (1).Name := To_Unbounded_String (Name);
            return Files.Operations.Archives.Extraction.Testing.Names_Are_Extractable (One, Dos, Folded);
         end Extractable;
      begin
         for Unsafe of Files.Types.String_Vectors.Vector'
           ([To_Unbounded_String ("/etc/passwd"), To_Unbounded_String ("a/../../x"),
             To_Unbounded_String ("..\x"), To_Unbounded_String ("a/b\c"), To_Unbounded_String (".."),
             To_Unbounded_String ("./"), To_Unbounded_String ("a//b"), To_Unbounded_String ("")])
         loop
            Assert (not Extractable (To_String (Unsafe)), "unsafe archive name refused: " & To_String (Unsafe));
         end loop;
         --  A name an old Windows tool wrote with '\' separators is a path
         --  into its folder; a ':' is a name's own character where the host
         --  and the destination store it, and a DOS-rules destination
         --  refuses it. A refused entry is named.
         Assert (Extractable ("dir\report.txt"), "a '\'-separated name extracts into its folder");
         Assert (Extractable ("Meeting 10:30.txt") = (Hostkit.Fs.Separator /= '\'),
                 "a ':' is a name's own character off Windows");
         Assert (not Extractable ("Meeting 10:30.txt", Dos => True), "a DOS-rules destination refuses ':'");
         declare
            Two : Zlib.Archive_Entry_Array (1 .. 2);
         begin
            Two (1).Name := To_Unbounded_String ("fine.txt");
            Two (2).Name := To_Unbounded_String ("../escape.txt");
            Files_Suite.Support.Assert_Equal
              (Files.Operations.Archives.Extraction.Testing.First_Unextractable (Two, False, False), "../escape.txt",
               "the refused entry is named");
            Two (2).Name := To_Unbounded_String ("also fine.txt");
            Files_Suite.Support.Assert_Equal
              (Files.Operations.Archives.Extraction.Testing.First_Unextractable (Two, False, False), "",
                "all clear names none");
         end;
         Assert (Extractable ("dir/nul.txt") and then Extractable ("aux.c"),
                 "a POSIX destination stores Windows device names");
         for Unstorable of Files.Types.String_Vectors.Vector'
           ([To_Unbounded_String ("dir/nul.txt"), To_Unbounded_String ("aux.c"),
             To_Unbounded_String ("notes."), To_Unbounded_String ("a?b")])
         loop
            Assert (not Extractable (To_String (Unstorable), Dos => True),
                    "a DOS-rules destination refuses names Windows cannot store: " & To_String (Unstorable));
         end loop;
         Assert (Extractable ("dir/report.txt", Dos => True), "an ordinary name is fine on a DOS volume");
      end;
      Catalogue (1).Name := To_Unbounded_String ("Makefile");
      Catalogue (2).Name := To_Unbounded_String ("makefile");
      Assert (Files.Operations.Archives.Extraction.Testing.Names_Are_Extractable (Catalogue, False,
        Case_Insensitive => False),
              "names differing in case are distinct on a case-sensitive volume");
      Assert (not Files.Operations.Archives.Extraction.Testing.Names_Are_Extractable (Catalogue, False,
        Case_Insensitive => True),
              "names differing only in case collide on a case-insensitive volume");
      Catalogue (1).Name := To_Unbounded_String (Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Encode ("ΑΒΓ.txt"));
      Catalogue (2).Name := To_Unbounded_String (Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Encode ("αβγ.txt"));
      Assert (not Files.Operations.Archives.Extraction.Testing.Names_Are_Extractable (Catalogue, False,
        Case_Insensitive => True),
              "Greek names differing only in case collide on a case-insensitive volume too");

      Ada.Directories.Create_Path (Dir);
      Write_File (Source_Report, Report_Payload);
      Write_File (Source_Notes, Notes_Payload);

      --  Build a real ZIP archive holding both files next to the originals.
      Inputs (1) := To_Unbounded_String (Source_Report);
      Inputs (2) := To_Unbounded_String (Source_Notes);
      Names (1) := To_Unbounded_String ("report.txt");
      Names (2) := To_Unbounded_String ("notes.txt");
      Zlib.ZIP_Files (Inputs, Archive_Path, Names, Status => Build_Status);
      Assert (Build_Status = Zlib.Ok, "test archive is created" & ": " & Build_Status'Image);

      Load := Files_Suite.Listings.Load_Directory (Dir, Settings);
      Files.Model.Initialize (Model, Dir, Load.Items, Root);
      Select_Name (Model, "bundle.zip");

      Assert
        (Files.Commands.Status.Is_Enabled (Files.Commands.Extract_Archive_Command, Model),
         "extract command is enabled when an archive is selected");

      --  Through its helper, as the window extracts; the legs after it run
      --  the extraction in process, as a helper does, where they arm this
      --  process's hooks or look at what the extraction does itself.
      Files.Model.Jobs.Set_Background_Transfers (Model, True);
      Routed := Files.Controller.Execute_Non_Settings_Command (Files.Commands.Extract_Archive_Command, Model, Settings);
      Routed.Operation := Complete_Operation (Model, Settings, Routed.Operation);
      Await_View (Model, Settings);
      Files.Model.Jobs.Set_Background_Transfers (Model, False);
      Files_Suite.Support.Assert_Equal
        (Routed.Operation.Status,
         Files.Operation_Results.Operation_Success,
         "extract succeeds");
      Assert (Ada.Directories.Exists (Dest_Dir), "destination folder is created from the archive base name");
      Assert (Ada.Directories.Exists (Out_Report), "first archived file is extracted");
      Assert (Ada.Directories.Exists (Out_Notes), "second archived file is extracted");
      Files_Suite.Support.Assert_Equal
        (Project_Tools.Files.Read_Raw_File (Out_Report),
         Project_Tools.Files.Read_Raw_File (Source_Report),
         "first extracted file matches the original contents");
      Files_Suite.Support.Assert_Equal
        (Project_Tools.Files.Read_Raw_File (Out_Notes),
         Project_Tools.Files.Read_Raw_File (Source_Notes),
         "second extracted file matches the original contents");

      Select_Name (Model, "bundle.zip");
      Files.File_Identities.Testing.Set_Unavailable (True);
      begin
         Routed.Operation := Files.Operations.Archives.Extract_Selected (Model, Settings);
         Files.File_Identities.Testing.Set_Unavailable (False);
      exception
         when others =>
            Files.File_Identities.Testing.Set_Unavailable (False);
            raise;
      end;
      Assert
        (Routed.Operation.Status = Files.Operation_Results.Operation_Failed
         and then not Ada.Directories.Exists (Join (Dir, "bundle (1)")),
         "extraction does not publish a tree without a verifiable identity");
      Assert (No_Stage_Left, "and leaves no staging folder behind");

      --  The safety gate, end to end: Makefile and makefile are one name on
      --  a case-insensitive destination (macOS and Windows), so the archive
      --  is refused whole -- no folder, no staging left -- rather than one
      --  member silently overwriting the other. Elsewhere both come out.
      Write_File (Source_Report, "upper");
      Write_File (Source_Notes, "lower");
      Names (1) := To_Unbounded_String ("Makefile");
      --  zlib itself writes no such archive on Windows: made under another
      --  name of the same length, then renamed in the archive's bytes.
      Names (2) := To_Unbounded_String ("nakefile");
      Zlib.ZIP_Files (Inputs, Join (Dir, "cases.zip"), Names, Status => Build_Status);
      Assert (Build_Status = Zlib.Ok, "the case-colliding archive is created" & ": " & Build_Status'Image);
      Rename_Entry ("cases.zip", From => "nakefile", To => "makefile");
      Load := Files_Suite.Listings.Load_Directory (Dir, Settings);
      Files.Model.Initialize (Model, Dir, Load.Items, Root);
      Select_Name (Model, "cases.zip");
      Routed.Operation := Files.Operations.Archives.Extract_Selected (Model, Settings);
      if Hostkit.Host."=" (Hostkit.Host.Current, Hostkit.Host.Linux) then
         Files_Suite.Support.Assert_Equal
           (Routed.Operation.Status, Files.Operation_Results.Operation_Success,
            "a case-sensitive destination takes both names");
         Assert (Ada.Directories.Exists (Join (Join (Dir, "cases"), "Makefile"))
                 and then Ada.Directories.Exists (Join (Join (Dir, "cases"), "makefile")),
                 "and both members are there");
      else
         Files_Suite.Support.Assert_Equal
           (Routed.Operation.Status, Files.Operation_Results.Operation_Failed,
            "a case-insensitive destination refuses names that fold together");
         Assert (not Ada.Directories.Exists (Join (Dir, "cases")), "no folder is made for it");
         Assert (No_Stage_Left, "and no staging folder is left behind");
      end if;

      --  An entry that would leave the folder is refused by name: the
      --  message says which, not only that the archive failed. Written under
      --  a safe name of the same length, then renamed in the archive's bytes.
      Names (1) := To_Unbounded_String ("aa_b.txt");
      Names (2) := To_Unbounded_String ("notes.txt");
      Zlib.ZIP_Files (Inputs, Join (Dir, "escape.zip"), Names, Status => Build_Status);
      Assert (Build_Status = Zlib.Ok, "the archive to tamper with is created" & ": " & Build_Status'Image);
      Rename_Entry ("escape.zip", From => "aa_b.txt", To => "../b.txt");
      Load := Files_Suite.Listings.Load_Directory (Dir, Settings);
      Files.Model.Initialize (Model, Dir, Load.Items, Root);
      Select_Name (Model, "escape.zip");
      Routed.Operation := Files.Operations.Archives.Extract_Selected (Model, Settings);
      Files_Suite.Support.Assert_Equal
        (Routed.Operation.Status, Files.Operation_Results.Operation_Failed, "an escaping entry is refused");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Last_Error_Key (Model), "error.extract.entry_refused", "with the message that names it");
      Files_Suite.Support.Assert_Equal (Files.Model.Last_Error_Path (Model), "../b.txt", "naming that entry");
      Assert (not Ada.Directories.Exists (Join (Root, "b.txt")), "nothing is written outside");
      --  The same refusal through the helper, as the window runs it: the
      --  entry it names comes back with the key.
      Files_Suite.Support.Models.Open_Folder (Model, Dir, Settings, Home => Root);
      Select_Name (Model, "escape.zip");
      Routed := Files.Controller.Execute_Non_Settings_Command (Files.Commands.Extract_Archive_Command, Model, Settings);
      Assert (Files.Model.Jobs.Foreground_Job_Is_Active (Model), "the extraction runs on a helper");
      Files_Suite.Support.Discard (Files_Suite.Support.Models.Finish_Paste (Model, Settings));
      Await_Scheduled_Read (Model, Settings, "extract selected operation");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Last_Error_Key (Model), "error.extract.entry_refused", "the helper's refusal is said");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Last_Error_Path (Model), "../b.txt", "naming the entry the helper refused");
      Assert (not Ada.Directories.Exists (Join (Root, "b.txt")), "nothing is written outside by the helper");
      --  A second message the helper says beside its error comes back with
      --  it, through the result's wire, and is shown beside it.
      Select_Name (Model, "escape.zip");
      Routed := Files.Controller.Execute_Non_Settings_Command (Files.Commands.Extract_Archive_Command, Model, Settings);
      declare
         Job : constant Files.Jobs.Process.Session := Files.Model.Jobs.Background_Operation (Model);
         Finished, Cancelled : Boolean := False;
      begin
         Assert (Files.Model.Jobs.Foreground_Job_Is_Active (Model), "the extraction runs on a helper again");
         for Attempt in Files_Suite.Support.Timing.Polling loop
            Files.Jobs.Process.Poll (Job, Finished, Cancelled);
            exit when Finished;
         end loop;
         Assert (Finished and then not Cancelled, "the helper finishes");
         Files.Job_Drivers.Operation.Testing.Replace_Result_Notice
           (Files.Jobs.Process.Path (Job, Files.Jobs.Process.Result_File), "error.paste.undo_unavailable");
      end;
      Files_Suite.Support.Discard (Files_Suite.Support.Models.Finish_Paste (Model, Settings));
      Await_Scheduled_Read (Model, Settings, "the refused extraction");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Last_Error_Path (Model), "../b.txt", "the helper's refusal still names its entry");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Last_Error_Notice (Model), "error.paste.undo_unavailable",
         "and the notice the helper said beside it is shown, after the window's read");
      Files.Model.Jobs.Set_Background_Transfers (Model, False);

      --  The extracted folder is on the device before it is published, as a
      --  compressed archive is: an extracted file that cannot be flushed
      --  fails the extraction and leaves nothing behind.
      Load := Files_Suite.Listings.Load_Directory (Dir, Settings);
      Files.Model.Initialize (Model, Dir, Load.Items, Root);
      Select_Name (Model, "bundle.zip");
      Files.IO.Durability.Testing.Fail_Syncs_Ending_With ("/notes.txt");
      begin
         Routed.Operation :=
           Files.Operations.Archives.Extract_Selected (Model, Settings);
      exception
         when others =>
            Files.IO.Durability.Testing.Clear;
            raise;
      end;
      Files.IO.Durability.Testing.Clear;
      Files_Suite.Support.Assert_Equal
        (Routed.Operation.Status, Files.Operation_Results.Operation_Failed, "an extraction it cannot flush fails");
      Assert (not Ada.Directories.Exists (Join (Dir, "bundle (1)")), "and publishes no folder");
      Assert (No_Stage_Left, "and leaves no staging folder behind");

      --  A member whose data is damaged says so, rather than only that the
      --  archive failed: the first member's first data byte is flipped.
      declare
         Bytes     : String := Project_Tools.Files.Read_Raw_File (Archive_Path);
         --  The local header's name and extra lengths (offsets 26 and 28),
         --  then the data after the 30-byte header.
         function U16 (At_Offset : Natural) return Natural is
           (Character'Pos (Bytes (Bytes'First + At_Offset))
            + 256 * Character'Pos (Bytes (Bytes'First + At_Offset + 1)));
         Data_At   : constant Positive := Bytes'First + 30 + U16 (26) + U16 (28);
      begin
         Bytes (Data_At) := Character'Val (255 - Character'Pos (Bytes (Data_At)));
         Write_Binary_File (Join (Dir, "damaged.zip"), Bytes);
      end;
      Load := Files_Suite.Listings.Load_Directory (Dir, Settings);
      Files.Model.Initialize (Model, Dir, Load.Items, Root);
      Select_Name (Model, "damaged.zip");
      Routed.Operation := Files.Operations.Archives.Extract_Selected (Model, Settings);
      Files_Suite.Support.Assert_Equal
        (Routed.Operation.Status, Files.Operation_Results.Operation_Failed, "a damaged archive is not extracted");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Last_Error_Key (Model), "error.extract.damaged", "with the message that says it is damaged");
      Assert (not Ada.Directories.Exists (Join (Dir, "damaged")), "and publishes no folder");
      Assert (No_Stage_Left, "and leaves no staging folder behind");
   end Test_Extract_Selected_Operation;
