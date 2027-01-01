with Ada.Streams;
with Files.Operations.Archives.Tars.Testing;
with Files.Operations.Archives.Tars;
with Hostkit.Fs;
with Tarlib.Errors;
with Tarlib.Files;
with Tarlib.Writers;
separate (Files_Suite.Archives)
   --  Zstandard archives through the commands: a folder compressed and
   --  extracted again; archives other tools make (a leading "./", links, a
   --  pipe); names that climb, damage and a cut refused with nothing left
   --  behind; and a single compressed file.
   procedure Test_Zstandard_Archives (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Zlib.Status_Code;
      Settings  : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Dir       : constant String := Join (Root, "zstandard");
      --  Three in a row are past the 100 and 255 characters a tar header
      --  holds; on Windows past the 100 alone, as Ada.Directories makes no
      --  path over 260 there.
      Long_Name : constant String := [1 .. (if Hostkit.Host.Current = Hostkit.Host.Windows then 35 else 90) => 'n'];
      Payload   : constant String := [1 .. 300_000 => 'z'];
      Model     : Files.Model.Window_Model;
      Step      : Files.Operation_Results.Operation_Result;

      procedure Check (Result : Tarlib.Errors.Status) is
      begin
         Assert (Tarlib.Errors.Is_Success (Result), "the test tar is written: " & Result.Code'Image);
      end Check;

      --  A name that climbs, which tarlib does not write: Make_Archive puts
      --  it in the place of one of the same length and header checksum.
      Tame     : constant String := "-//evil.txt";
      Climbing : constant String := "../evil.txt";

      --  Compress the tar Fill writes, which stays beside Dir, into Name.
      procedure Make_Archive
        (Name : String;
         Fill : not null access procedure (Tar : in out Tarlib.Writers.Writer))
      is
         Plain  : constant String := Join (Root, "plain.tar");
         Output : aliased Tarlib.Files.File_Output_Sink;
         Tar    : Tarlib.Writers.Writer;
         Result : Tarlib.Errors.Status;
         Status : Zlib.Status_Code;
      begin
         Tarlib.Files.Create_Write (Output, Plain, Result);
         Check (Result);
         Tar.Initialize (Output, Result);
         Check (Result);
         Fill (Tar);
         Tar.Finish (Result);
         Check (Result);
         Tarlib.Files.Close (Output, Result);
         Check (Result);
         declare
            Raw : String := Project_Tools.Files.Read_Raw_File (Plain);
         begin
            if Raw (Raw'First .. Raw'First + Tame'Length - 1) = Tame then
               Raw (Raw'First .. Raw'First + Tame'Length - 1) := Climbing;
               Write_Binary_File (Plain, Raw);
            end if;
         end;
         Zlib.Zstd_File (Plain, Join (Dir, Name), Natural'Last, Status);
         Files_Suite.Support.Assert_Equal (Status'Image, "OK", "the test archive is compressed");
      end Make_Archive;

      procedure Add_File (Tar : in out Tarlib.Writers.Writer; Name, Text : String) is
         Result : Tarlib.Errors.Status;
         Data   : Ada.Streams.Stream_Element_Array (1 .. Text'Length);
      begin
         for I in Data'Range loop
            Data (I) := Character'Pos (Text (Text'First + Integer (I) - 1));
         end loop;
         Tar.Begin_File (Name, Text'Length, Result);
         Check (Result);
         Tar.Write (Data, Result);
         Check (Result);
         Tar.End_Entry (Result);
         Check (Result);
      end Add_File;

      procedure Fill_Foreign (Tar : in out Tarlib.Writers.Writer) is
         Result : Tarlib.Errors.Status;
      begin
         Tar.Add_Directory ("./", Result);
         Check (Result);
         Add_File (Tar, "./real.txt", "real payload");
         Add_File (Tar, "./deep/in/file.txt", "deep payload");
         Tar.Add_Hard_Link ("./same.txt", "./real.txt", Result);
         Check (Result);
         Tar.Add_Symbolic_Link ("./deep/in/up.txt", "../../real.txt", Result);
         Check (Result);
         Tar.Add_Symbolic_Link ("./out", "../../../etc", Result);
         Check (Result);
         Tar.Add_FIFO ("./pipe", Result);
         Check (Result);
      end Fill_Foreign;

      procedure Fill_Bag (Tar : in out Tarlib.Writers.Writer) is
      begin
         Add_File (Tar, "bag/data.txt", Payload);
      end Fill_Bag;

      --  Two files whose second would overwrite the first.
      procedure Fill_Twice (Tar : in out Tarlib.Writers.Writer) is
      begin
         Add_File (Tar, "twice.txt", "one");
         Add_File (Tar, "./twice.txt", "two");
      end Fill_Twice;

      --  A file whose name Make_Archive makes climb.
      procedure Fill_Climbing (Tar : in out Tarlib.Writers.Writer) is
      begin
         Add_File (Tar, Tame, "evil payload");
      end Fill_Climbing;

      --  Extract the archive Name of Dir through the command, in a helper.
      procedure Extract (Name : String) is
      begin
         Files_Suite.Support.Models.Open_Folder (Model, Dir, Settings);
         Select_Name (Model, Name);
         Step := Complete_Operation (Model, Settings, Operation_Commands.Extract_Selected (Model, Settings));
         Await_View (Model, Settings);
      end Extract;

      --  Extracting Name fails, says Error, and leaves no folder Made.
      procedure Refused (Name, Made, Error : String) is
      begin
         Extract (Name);
         Files_Suite.Support.Assert_Equal
           (Step.Status, Files.Operation_Results.Operation_Failed, Name & " is not extracted");
         Files_Suite.Support.Assert_Equal (Files.Model.Last_Error_Key (Model), Error, Name & " says why");
         Assert (not Ada.Directories.Exists (Join (Dir, Made)), Name & " leaves nothing behind");
      end Refused;

      --  From without its last -Count bytes, as To.
      procedure Copy_Part (From, To : String; Count : Integer) is
         Raw : constant String := Project_Tools.Files.Read_Raw_File (Join (Dir, From));
      begin
         Write_Binary_File (Join (Dir, To), Raw (Raw'First .. Raw'First + (Raw'Length + Count) - 1));
      end Copy_Part;
   begin
      Reset_Root;
      declare
         Bag : constant String := Join (Dir, "bag");
         Deep : constant String := Join (Join (Join (Bag, Long_Name), Long_Name), Long_Name);
      begin
         Ada.Directories.Create_Path (Join (Bag, "empty"));
         Ada.Directories.Create_Path (Deep);
         Write_Binary_File (Join (Bag, "data.txt"), Payload);
         Write_Binary_File (Join (Bag, "none.txt"), "");
         Write_Binary_File (Join (Deep, "deep.txt"), "deep payload");
         Files_Suite.Support.Models.Open_Folder (Model, Dir, Settings);
         Select_Name (Model, "bag");
         Step := Complete_Operation
           (Model, Settings,
            Operation_Commands.Compress_Selected
              (Model, Settings, Files.Operations.Archives.Tar_Zstandard_Archive));
         Await_View (Model, Settings);
         Files_Suite.Support.Assert_Equal
           (Step.Status, Files.Operation_Results.Operation_Success, "a folder is compressed");
         Assert (Ada.Directories.Exists (Join (Dir, "bag.tar.zst")), "into bag.tar.zst beside it");
         Assert (Natural (Ada.Directories.Size (Join (Dir, "bag.tar.zst"))) < Payload'Length / 10,
                 "the archive is compressed");
         Ada.Directories.Rename (Bag, Join (Root, "bag"));
         Extract ("bag.tar.zst");
         Files_Suite.Support.Assert_Equal
           (Step.Status, Files.Operation_Results.Operation_Success, "the archive is extracted");
         declare
            Again : constant String := Join (Bag, "bag");
         begin
            Assert (File_Has_Bytes (Join (Again, "data.txt"), Payload), "a file has its bytes again");
            Assert (Ada.Directories.Exists (Join (Again, "none.txt"))
                    and then Natural (Ada.Directories.Size (Join (Again, "none.txt"))) = 0,
                    "an empty file is there again");
            Assert (Ada.Directories.Exists (Join (Again, "empty")), "an empty folder is there again");
            Assert
              (File_Has_Bytes
                 (Join (Join (Join (Join (Again, Long_Name), Long_Name), Long_Name), "deep.txt"), "deep payload"),
               "a long path is there again");
         end;
         Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings));
         Await_View (Model, Settings);
         Assert (not Ada.Directories.Exists (Bag), "Undo removes the extracted folder");
      end;

      --  The same tar as other tools leave it.
      declare
         Tar    : constant String := Join (Root, "plain.tar");
         Status : Zlib.Status_Code;

         procedure Check_Packing (Name : String; Is_Packed : Boolean := True) is
            Made : constant String := Join (Dir, "packing");
         begin
            Assert (Status = Zlib.Ok, Name & " is written");
            Extract (Name);
            Files_Suite.Support.Assert_Equal
              (Step.Status, Files.Operation_Results.Operation_Success, Name & " is extracted");
            Assert (File_Has_Bytes (Join (Join (Made, "bag"), "data.txt"), Payload), Name & " gives the file back");
            Ada.Directories.Delete_Tree (Made);
            if Is_Packed then
               Copy_Part (Name, "cut-" & Name, -20);
               Refused ("cut-" & Name, "cut-packing", "error.extract.damaged");
            end if;
         end Check_Packing;

         Limit : constant Interfaces.Unsigned_64 := Interfaces.Unsigned_64'Last;
      begin
         Make_Archive ("packing.tar.zst", Fill_Bag'Access);
         Status := Zlib.Ok;
         Ada.Directories.Copy_File (Tar, Join (Dir, "packing.tar"));
         Check_Packing ("packing.tar", Is_Packed => False);
         Zlib.GZip_File (Tar, Join (Dir, "packing.tar.gz"), Status => Status);
         Check_Packing ("packing.tar.gz");
         Zlib.Compress_File (Zlib.BZip2_Stream, Tar, Join (Dir, "packing.tar.bz2"), Limit, Status);
         Check_Packing ("packing.tar.bz2");
         Zlib.Compress_File (Zlib.XZ_Stream, Tar, Join (Dir, "packing.tar.xz"), Limit, Status);
         Check_Packing ("packing.tar.xz");
         Ada.Directories.Copy_File (Join (Dir, "packing.tar.xz"), Join (Dir, "packing.txz"));
         Check_Packing ("packing.txz", Is_Packed => False);
      end;

      Make_Archive ("foreign.tzst", Fill_Foreign'Access);
      Extract ("foreign.tzst");
      Files_Suite.Support.Assert_Equal
        (Step.Status, Files.Operation_Results.Operation_Success, "another tool's archive is extracted");
      declare
         Made : constant String := Join (Dir, "foreign");
      begin
         Assert (File_Has_Bytes (Join (Made, "real.txt"), "real payload"), "its file");
         Assert (File_Has_Bytes (Join (Join (Join (Made, "deep"), "in"), "file.txt"), "deep payload"),
                 "a file whose folders it did not list");
         Assert (File_Has_Bytes (Join (Made, "same.txt"), "real payload"), "its hard link");
         Assert (not Hostkit.Fs.Is_Link (Join (Made, "out"))
                 and then not Ada.Directories.Exists (Join (Made, "out")),
                 "a link that leads out is not made");
         Assert (not Ada.Directories.Exists (Join (Made, "pipe")), "a pipe is not made");
         --  Windows makes a link only for those it lets.
         Assert (Hostkit.Host.Current = Hostkit.Host.Windows
                 or else (Hostkit.Fs.Is_Link (Join (Join (Join (Made, "deep"), "in"), "up.txt"))
                          and then File_Has_Bytes
                            (Join (Join (Join (Made, "deep"), "in"), "up.txt"), "real payload")),
                 "a link that stays inside is made");
         Files_Suite.Support.Assert_Equal
           (Files.Model.Last_Error_Key (Model), "error.extract.entries_skipped", "what was left out is said");
      end;

      Make_Archive ("clash.tar.zst", Fill_Twice'Access);
      Refused ("clash.tar.zst", "clash", "error.extract.entry_refused");
      Make_Archive ("climb.tar.zst", Fill_Climbing'Access);
      Refused ("climb.tar.zst", "climb", "error.extract.failed");
      Assert (not Ada.Directories.Exists (Join (Dir, "evil.txt"))
              and then not Ada.Directories.Exists (Join (Root, "evil.txt")),
              "nothing is written outside the archive's folder");
      Copy_Part ("bag.tar.zst", "cut.tar.zst", -20);
      Refused ("cut.tar.zst", "cut", "error.extract.damaged");
      Write_Binary_File (Join (Dir, "words.tar.zst"), "these are only words");
      Refused ("words.tar.zst", "words", "error.extract.damaged");

      declare
         Status : Zlib.Status_Code;
      begin
         Write_Binary_File (Join (Root, "notes.txt"), "one file's payload");
         Zlib.Zstd_File (Join (Root, "notes.txt"), Join (Dir, "notes.txt.zst"), Natural'Last, Status);
         Assert (Status = Zlib.Ok, "a single file is compressed");
      end;
      Extract ("notes.txt.zst");
      Files_Suite.Support.Assert_Equal
        (Step.Status, Files.Operation_Results.Operation_Success, "a single compressed file is extracted");
      Assert (File_Has_Bytes (Join (Join (Dir, "notes.txt"), "notes.txt"), "one file's payload"),
              "under its own name");

      declare
         use Files.Operations.Archives.Tars.Testing;
      begin
         Assert (Stays_Below ("a", "b") and then Stays_Below ("a/b", "../c") and then Stays_Below ("a/b", "..")
                 and then Stays_Below ("a", ".") and then Stays_Below ("a", "./b/") and then Stays_Below ("a/b", "../"),
                 "links that stay below the folder");
         Assert (not Stays_Below ("a", "/etc") and then not Stays_Below ("a", "..")
                 and then not Stays_Below ("a", "../b") and then not Stays_Below ("a/b", "../../c")
                 and then not Stays_Below ("a/b", "c/../../d") and then not Stays_Below ("a", ""),
                 "links that lead out, or could through another link");
      end;
      Assert (Files.Operations.Archives.Tars.Content_Name ("Report.TAR.ZST") = "Report"
              and then Files.Operations.Archives.Tars.Content_Name ("report.tzst") = "report"
              and then Files.Operations.Archives.Tars.Content_Name ("report.tar.xz") = "report"
              and then Files.Operations.Archives.Tars.Content_Name ("report.tbz2") = "report"
              and then Files.Operations.Archives.Tars.Content_Name ("notes.txt.bz2") = "notes.txt"
              and then Files.Operations.Archives.Tars.Content_Name ("notes.txt.zst") = "notes.txt",
              "an archive's folder is named without its endings");
   end Test_Zstandard_Archives;
