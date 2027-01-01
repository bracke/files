separate (Files.Text_Extraction.Unpacking)
procedure Read
  (Tables         : Character_Tables;
   Path           : String;
   Scratch        : String;
   Put            : not null access procedure (Text : String);
   Go_On          : not null access function return Boolean;
   Missed         : out Shortfall;
   Skip_Page_Code : Boolean := False)
is
   use type Hostkit.Fs.Entry_Kind;
   use type Zlib.Byte;
   use type Zlib.Status_Code;

   Unpacked : Long_Long_Integer := 0;
   Folders  : Natural := 0;

   procedure Look_Through (Data : in out Bytes; Depth : Natural);
   procedure Read_File (Name : String; Depth : Natural);

   function Stops return Boolean is (Missed.Cut_Short or else not Go_On.all);

   ----------------------------
   -- What a stream holds    --
   ----------------------------

   --  Gathers what a stream unpacks to and looks through it a part at a
   --  time.
   type Gatherer is limited record
      Held  : Bytes_Access;
      Used  : Natural := 0;
      Total : Long_Long_Integer := 0;
      Depth : Natural := 0;
   end record;

   procedure Look (Into : in out Gatherer) is
   begin
      if Into.Used > 0 and then not Stops then
         Look_Through (Into.Held (1 .. Into.Used), Into.Depth + 1);
      end if;
      Into.Used := 0;
   end Look;

   procedure Take (Into : in out Gatherer; Piece : Bytes; Continue : in out Boolean) is
      From : Natural := Piece'First;
   begin
      while From <= Piece'Last loop
         if Into.Held = null or else Into.Used = Into.Held'Last then
            if Into.Held /= null and then Into.Used = Stream_Part then
               Look (Into);
            else
               declare
                  Larger : constant Bytes_Access :=
                    new Bytes (1 .. Natural'Min (Stream_Part, Natural'Max (65_536, 4 * Into.Used)));
               begin
                  if Into.Held /= null then
                     Larger (1 .. Into.Used) := Into.Held (1 .. Into.Used);
                     Free (Into.Held);
                  end if;
                  Into.Held := Larger;
               end;
            end if;
         end if;
         declare
            Count : constant Positive :=
              Natural'Min (Piece'Last - From + 1, Into.Held'Last - Into.Used);
         begin
            Into.Held (Into.Used + 1 .. Into.Used + Count) := Piece (From .. From + Count - 1);
            Into.Used := Into.Used + Count;
            Into.Total := Into.Total + Long_Long_Integer (Count);
            Unpacked := Unpacked + Long_Long_Integer (Count);
            From := From + Count;
         end;
      end loop;
      if Unpacked > Most_Unpacked then
         Missed.Cut_Short := True;
      end if;
      Continue := not Stops;
   end Take;

   -------------
   -- Streams --
   -------------

   type Stream_Kind is (Gzip, Zlib_Stream, Raw_Deflate, Bzip2, Xz, Zstandard, Lz4, Lzma, Compress);

   --  Unpack the stream at First, as far as it goes: a damaged one's
   --  beginning is text too. Past is the first byte after it.
   procedure Unpack
     (Data  : Bytes;
      First : Natural;
      Kind  : Stream_Kind;
      Into  : in out Gatherer;
      Past  : out Natural;
      Whole : out Boolean) is separate;

   --------------
   -- Archives --
   --------------

   --  Unpack an archive with the library's readers.
   procedure Open_Archive (Data : Bytes; Depth : Natural; Opened : out Boolean) is
      Status : Zlib.Status_Code;
      Below  : constant String :=
        Hostkit.Fs.Join (Scratch, "archive-" & Ada.Strings.Fixed.Trim (Folders'Image, Ada.Strings.Both));
      Copy   : constant String := Below & ".packed";
      File   : Ada.Streams.Stream_IO.File_Type;

      Removed : Hostkit.Fs.Delete_Tree_Outcome with Unreferenced;

      procedure Read_Folder (Folder : String) is
         procedure Visit (Name : String; Kind : Hostkit.Fs.Entry_Kind; Stop : in out Boolean) is
            Each : constant String := Hostkit.Fs.Join (Folder, Name);
         begin
            if Hostkit.Fs.Is_Link (Each) then
               null;
            elsif Kind = Hostkit.Fs.Directory_Entry then
               Read_Folder (Each);
            elsif Kind = Hostkit.Fs.Ordinary_File_Entry then
               Read_File (Each, Depth + 1);
            end if;
            Stop := Stops;
         end Visit;
      begin
         Files.IO.Fs_Primitives.For_Each_Listed (Folder, Visit'Access);
      end Read_Folder;
   begin
      Opened := False;
      Folders := Folders + 1;
      Hostkit.Fs.Create_Stream (File, Path => Copy);
      Bytes'Write (Ada.Streams.Stream_IO.Stream (File), Data);
      Ada.Streams.Stream_IO.Close (File);
      Files.IO.Fs_Primitives.Create_Directory (Below);
      Zlib.Extract_Archive_File_To_Directory
        (Copy, Below, "",
         Zlib.Archive_Limits'
           (Max_Output_Bytes => Interfaces.Unsigned_64 (Most_Unpacked), others => <>),
         Status);
      if Status in Zlib.Password_Required | Zlib.Invalid_Password then
         Missed.Enciphered := True;
      elsif Status = Zlib.Insufficient_Memory then
         Missed.Cut_Short := True;
      end if;
      Opened := Status = Zlib.Ok;
      Read_Folder (Below);
      --  What is left goes with Scratch.
      Removed := Hostkit.Fs.Delete_Tree_No_Follow (Below);
      Files.IO.Fs_Primitives.Delete_File (Copy);
   exception
      when Error : others =>
         Files.Diagnostics.Note (Error, "Files.Text_Extraction");
         if Ada.Streams.Stream_IO.Is_Open (File) then
            Ada.Streams.Stream_IO.Close (File);
         end if;
   end Open_Archive;

   ------------------
   -- Look_Through --
   ------------------

   procedure Look_Through (Data : in out Bytes; Depth : Natural) is separate;

   ---------------
   -- Read_File --
   ---------------

   procedure Read_File (Name : String; Depth : Natural) is
      use type GNAT.OS_Lib.File_Descriptor;
      File : GNAT.OS_Lib.File_Descriptor :=
        (if Depth = 0 then Files.IO.Fs_Primitives.Open_Regular_Read_Following_Links (Name)
         else Files.IO.Fs_Primitives.Open_Regular_Read (Name));
      Held : Bytes_Access;
      Used : Natural;
      Got  : Integer;
      Size : Long_Long_Integer;
   begin
      if File = GNAT.OS_Lib.Invalid_FD then
         Missed.Unreadable := True;
         return;
      end if;
      Size := Long_Long_Integer (GNAT.OS_Lib.File_Length64 (File));
      loop
         --  One byte more than is left, so a file that grew is read on.
         Held := new Bytes (1 .. Natural (Long_Long_Integer'Min (File_Part, Long_Long_Integer'Max (Size, 0) + 1)));
         Used := 0;
         loop
            Got := GNAT.OS_Lib.Read (File, Held (Used + 1)'Address, Natural'Min (Held'Last - Used, 2 ** 24));
            exit when Got <= 0;
            Used := Used + Got;
            exit when Used = Held'Last or else Stops;
         end loop;
         if Got < 0 then
            Missed.Unreadable := True;
         end if;
         if Used > 0 then
            Look_Through (Held (1 .. Used), Depth);
         end if;
         Free (Held);
         Size := Size - Long_Long_Integer (Used);
         exit when Got <= 0 or else Stops;
      end loop;
      GNAT.OS_Lib.Close (File);
   exception
      when Error : others =>
         Files.Diagnostics.Note (Error, "Files.Text_Extraction");
         Free (Held);
         if File /= GNAT.OS_Lib.Invalid_FD then
            GNAT.OS_Lib.Close (File);
            File := GNAT.OS_Lib.Invalid_FD;
         end if;
         Missed.Unreadable := True;
   end Read_File;
begin
   Missed := (others => <>);
   Read_File (Path, 0);
end Read;
