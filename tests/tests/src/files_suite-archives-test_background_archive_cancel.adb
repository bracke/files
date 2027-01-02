with Ada.Containers.Indefinite_Ordered_Sets;
with Ada.Environment_Variables;
with Files.Job_Drivers.Foreground;
with Files.Jobs.Process.Testing;
with Files.Model.Jobs;
with Files_Suite.Listings;
with Files_Suite.Support.Timing;
separate (Files_Suite.Archives)
   --  The window's extraction and compression, cancelled part-way: with
   --  background transfers on, as the GUI always runs, each runs in a
   --  helper, held where it asks whether its job is cancelled
   --  (FILES_TEST_ARCHIVE_PAUSE) until the cancel reaches it. A batch
   --  cancelled during its second archive keeps the first, published and
   --  undoable, and publishes nothing of the second; a cancelled compression
   --  publishes no archive. Neither leaves a stage, and neither says an
   --  error: a cancel is no failure.
   procedure Test_Background_Archive_Cancel (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings    : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Extract_Dir  : constant String := Join (Root, "cancel-extract");
      Compress_Dir : constant String := Join (Root, "cancel-compress");
      Reached      : constant String := Root & "-archive-held";
      Environment  : Environment_Guard;
      Model        : Files.Model.Window_Model;
      Step         : Files.Operation_Results.Operation_Result;

      --  A window on Directory, transferring in the background as Background
      --  says, with every item selected.
      procedure Show (Directory : String; Background : Boolean) is
         Load : constant Files.File_System.Directory_Load_Result :=
           Files_Suite.Listings.Load_Directory (Directory, Settings);
      begin
         Assert (Load.Success, "the folder loads: " & Directory);
         Files.Model.Initialize (Model, Directory, Load.Items, Root);
         Files.Model.Jobs.Set_Background_Transfers (Model, Background);
         Files.Model.Selection.Select_All_Visible (Model);
      end Show;

      --  The names Directory holds, hidden ones (a stage) included, sorted.
      function Entries_Of (Directory : String) return String is
         package Sorted_Names is new Ada.Containers.Indefinite_Ordered_Sets (String);
         Search : Ada.Directories.Search_Type;
         Item   : Ada.Directories.Directory_Entry_Type;
         Names  : Sorted_Names.Set;
         Result : Unbounded_String;
      begin
         Ada.Directories.Start_Search (Search, Directory, "");
         while Ada.Directories.More_Entries (Search) loop
            Ada.Directories.Get_Next_Entry (Search, Item);
            declare
               Name : constant String := Ada.Directories.Simple_Name (Directory_Entry => Item);
            begin
               if Name /= "." and then Name /= ".." then
                  Names.Include (Name);
               end if;
            end;
         end loop;
         Ada.Directories.End_Search (Search);
         for Name of Names loop
            Append (Result, Name & ";");
         end loop;
         return To_String (Result);
      end Entries_Of;

      --  Start Started's helper held at Archive, wait until it is held,
      --  then cancel it and collect what the window shows.
      procedure Cancel_Held
        (Archive : String;
         Point   : String;
         Start   : not null access procedure;
         What    : String)
      is
         Held : Boolean := False;
      begin
         if Ada.Directories.Exists (Reached) then
            Ada.Directories.Delete_File (Reached);
         end if;
         Ada.Environment_Variables.Set ("FILES_TEST_ARCHIVE_PAUSE", Reached);
         Ada.Environment_Variables.Set ("FILES_TEST_ARCHIVE_PAUSE_AT", Archive);
         Ada.Environment_Variables.Set ("FILES_TEST_ARCHIVE_PAUSE_POINT", Point);
         Start.all;
         Ada.Environment_Variables.Clear ("FILES_TEST_ARCHIVE_PAUSE");
         Ada.Environment_Variables.Clear ("FILES_TEST_ARCHIVE_PAUSE_AT");
         Ada.Environment_Variables.Clear ("FILES_TEST_ARCHIVE_PAUSE_POINT");
         Assert (Files.Model.Jobs.Foreground_Job_Is_Active (Model), What & " runs in a helper");
         for Attempt in Files_Suite.Support.Timing.Polling loop
            Held := Ada.Directories.Exists (Reached);
            exit when Held;
         end loop;
         Assert (Held, What & ": the helper is held at " & Archive & " (" & Point & ")");
         Files.Job_Drivers.Foreground.Cancel (Model);
         Finish_Background_Operation (Model, Settings, Step);
         Await_View (Model, Settings);
         Files_Suite.Support.Assert_Equal
           (Files.Model.Last_Error_Key (Model), "", What & ": a cancel says no error");
      end Cancel_Held;

      procedure Start_Extract is
      begin
         Step := Operation_Commands.Extract_Selected (Model, Settings);
      end Start_Extract;

      --  ZIP, extracted and polled by zlib, and Zstandard, by files itself.
      Format : Files.Operations.Archives.Archive_Format := Files.Operations.Archives.Zip_Archive;

      function Ending return String is
        (case Format is
            when Files.Operations.Archives.Zip_Archive => ".zip",
            when Files.Operations.Archives.Tar_Gzip_Archive => ".tar.gz",
            when Files.Operations.Archives.Tar_Xz_Archive => ".tar.xz",
            when others => ".tar.zst");

      procedure Start_Compress is
      begin
         Step := Operation_Commands.Compress_Selected (Model, Settings, Format);
      end Start_Compress;

      type Name_Access is access constant String;
      One : aliased constant String := "one";
      Two : aliased constant String := "two";
      Archive_Names : constant array (1 .. 2) of Name_Access := [One'Access, Two'Access];
      Working       : aliased constant String := "Working";
      Publishing    : aliased constant String := "Publishing";
      Extract_Points : constant array (1 .. 2) of Name_Access := [Working'Access, Publishing'Access];
      Undo_Before   : Files.Types.String_Vectors.Vector;

      --  Both cancels, in Format.
      procedure Run_Format is
      begin
         --  Two archives to extract, made in the window and their sources gone.
         for Name of Archive_Names loop
            Write_Binary_File (Join (Extract_Dir, Name.all & ".txt"), Name.all & " payload");
            Show (Extract_Dir, Background => False);
            Select_Name (Model, Name.all & ".txt");
            Step := Operation_Commands.Compress_Selected (Model, Settings, Format);
            Files_Suite.Support.Assert_Equal
              (Step.Status, Files.Operation_Results.Operation_Success,
               "the archive to extract is made: " & Name.all);
            Ada.Directories.Delete_File (Join (Extract_Dir, Name.all & ".txt"));
         end loop;
         Files_Suite.Support.Assert_Equal
           (Entries_Of (Extract_Dir), "one" & Ending & ";two" & Ending & ";", "the two archives are ready");

         --  Extraction cancelled during the second archive: while it
         --  is extracted, and once it is whole, before it is published.
         for Point of Extract_Points loop
            Show (Extract_Dir, Background => True);
            Cancel_Held ("two" & Ending, Point.all, Start_Extract'Access, "extraction (" & Point.all & ")");
            Files_Suite.Support.Assert_Equal
              (Entries_Of (Extract_Dir), "one;one" & Ending & ";two" & Ending & ";",
               "the first archive is extracted, the second not at all, and no stage is left (" & Point.all & ")");
            Files_Suite.Support.Assert_Equal
              (Project_Tools.Files.Read_Raw_File (Join (Join (Extract_Dir, "one"), "one.txt")), "one payload",
               "the first archive's folder is complete (" & Point.all & ")");
            declare
               Undone : constant Files.Types.String_Vectors.Vector := Files.Model.History.Undo_From_Paths (Model);
            begin
               Assert (Natural (Undone.Length) = 1
                       and then To_String (Undone.First_Element) = Join (Extract_Dir, "one"),
                       "Undo covers the archive published before the cancel, and only it (" & Point.all & ")");
            end;
            Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings));
            Await_View (Model, Settings);
            Files_Suite.Support.Assert_Equal
              (Entries_Of (Extract_Dir), "one" & Ending & ";two" & Ending & ";",
               "undoing it removes the first archive's folder (" & Point.all & ")");
         end loop;

         Ada.Directories.Delete_File (Join (Extract_Dir, "one" & Ending));
         Ada.Directories.Delete_File (Join (Extract_Dir, "two" & Ending));

         --  Compression cancelled between writing the archive and publishing it.
         Write_File (Join (Compress_Dir, "a.txt"), "a payload");
         Write_File (Join (Compress_Dir, "b.txt"), "b payload");
         Show (Compress_Dir, Background => True);
         Undo_Before := Files.Model.History.Undo_From_Paths (Model);
         Cancel_Held ("a" & Ending, "Publishing", Start_Compress'Access, "compression");
         if Format in Files.Operations.Archives.Tar_Format then
            --  Its writer asks as it writes, too.
            Files_Suite.Support.Assert_Equal
              (Entries_Of (Compress_Dir), "a.txt;b.txt;", "nothing is there before the second try");
            Show (Compress_Dir, Background => True);
            Cancel_Held ("a" & Ending, "Working", Start_Compress'Access, "compression while writing");
         end if;
         Files_Suite.Support.Assert_Equal
           (Entries_Of (Compress_Dir), "a.txt;b.txt;",
            "a cancelled compression publishes no archive and leaves no stage");
         Assert (Files.Types.String_Vectors."=" (Files.Model.History.Undo_From_Paths (Model), Undo_Before),
                 "a cancelled compression records no Undo");
      end Run_Format;
   begin
      --  Put back as they were after the test, on failure too.
      Save (Environment, "FILES_TEST_ARCHIVE_PAUSE");
      Save (Environment, "FILES_TEST_ARCHIVE_PAUSE_AT");
      Save (Environment, "FILES_TEST_ARCHIVE_PAUSE_POINT");
      Reset_Root;
      --  What is tested is what a helper that ends by itself leaves: on a
      --  busy machine it may take longer than it has before it is ended.
      Files.Jobs.Process.Testing.Shorten_Cancel_Grace (20_000);
      Ada.Directories.Create_Path (Extract_Dir);
      Ada.Directories.Create_Path (Compress_Dir);

      for Archive_Format in Files.Operations.Archives.New_Archive_Format loop
         if Archive_Format /= Files.Operations.Archives.Seven_Zip_Archive then
            Format := Archive_Format;
            Run_Format;
         end if;
      end loop;
      Ada.Directories.Delete_File (Reached);
      Files.Jobs.Process.Testing.Restore_Cancel_Grace;
   exception
      when others =>
         Files.Jobs.Process.Testing.Restore_Cancel_Grace;
         raise;
   end Test_Background_Archive_Cancel;
