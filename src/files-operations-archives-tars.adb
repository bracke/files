with Ada.Calendar.Formatting;
with Ada.Containers.Vectors;
with Ada.Directories;
with Ada.Exceptions;
with Ada.IO_Exceptions;
with Ada.Real_Time;
with Ada.Streams;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Unchecked_Deallocation;
with GNAT.OS_Lib;
with Interfaces;

with Hostkit.Fs;
with Hostkit.Metadata;
with Hostkit.Regular_Files;
with Tarlib.Entries;
with Tarlib.Errors;
with Tarlib.Inputs;
with Tarlib.Outputs;
with Tarlib.Readers;
with Tarlib.Writers;

with Files.Diagnostics;
with Files.File_Types;
with Files.IO.Fs_Primitives;
with Files.Name_Parts;
with Files.Operations.Archives.Extraction;
with Files.Timing;

package body Files.Operations.Archives.Tars is
   use Ada.Strings.Unbounded;
   use type Ada.Directories.File_Kind;
   use type Ada.Real_Time.Time;
   use type Ada.Streams.Stream_Element_Offset;
   use type GNAT.OS_Lib.File_Descriptor;
   use type Interfaces.Unsigned_32;
   use type Interfaces.Unsigned_64;
   use type Tarlib.Entries.Entry_Kind;
   use type Tarlib.Errors.Status_Code;
   use type Zlib.Status_Code;

   Trace_Name : constant String := "Files.Operations.Archives.Tars";

   Chunk_Bytes : constant := 128 * 1024;
   --  How much is worked through between two questions whether the job is
   --  cancelled.
   Poll_Bytes  : constant := 4 * 1024 * 1024;

   --  Matches are looked for this far back when writing (4 MiB).
   Write_Window_Log : constant := 22;
   --  The widest window an archive may ask for: what the zstd tool accepts.
   Max_Read_Window  : constant := 128 * 1024 * 1024;

   Owner_May_Run : constant := 8#100#;

   subtype Chunk is Zlib.Byte_Array (1 .. Chunk_Bytes);
   subtype Elements is Ada.Streams.Stream_Element_Array (1 .. Chunk_Bytes);

   --  Raised by a source or sink whose job is cancelled, past tarlib, which
   --  has no word for it.
   Work_Cancelled : exception;

   --  The status in a Zlib_Error's message, which names the code it stands
   --  for; one that says it in words is of a damaged stream.
   function Status_Of (Message : String) return Zlib.Status_Code is
   begin
      for Code in Zlib.Status_Code loop
         if Code /= Zlib.Ok and then Message = Code'Image then
            return Code;
         end if;
      end loop;
      return Zlib.Invalid_Header;
   end Status_Of;

   --  What Failure means to the caller: a cancel, what the codec says, or
   --  else Otherwise.
   function Outcome_Of
     (Failure : Ada.Exceptions.Exception_Occurrence; Otherwise : Zlib.Status_Code) return Zlib.Status_Code
   is
      use type Ada.Exceptions.Exception_Id;
      Id : constant Ada.Exceptions.Exception_Id := Ada.Exceptions.Exception_Identity (Failure);
   begin
      return
        (if Id = Work_Cancelled'Identity then Zlib.Cancelled
         elsif Id = Zlib.Zlib_Error'Identity then Status_Of (Ada.Exceptions.Exception_Message (Failure))
         else Otherwise);
   end Outcome_Of;

   --  Counts Bytes of work on Archive and asks, at its start and every
   --  Poll_Bytes, whether its job is cancelled.
   procedure Count_Work (Archive : String; Unasked : in out Natural; Bytes : Natural) is
   begin
      Unasked := Unasked + Bytes;
      if Unasked >= Poll_Bytes then
         Unasked := 0;
         if Archive_Work_Cancelled (Archive, Working) then
            raise Work_Cancelled;
         end if;
      end if;
   end Count_Work;

   ----------------------------------------------------------------------
   --  Names
   ----------------------------------------------------------------------

   --  How what a file holds lies in it.
   type Packing is (Plain, Gzipped, Zstandard_Packed, Bzip2_Packed, Xz_Packed, Not_Packed_So);

   --  The packings zlib decodes by handing the text on (Decoder).
   subtype Handed_On is Packing range Bzip2_Packed .. Xz_Packed;

   --  What a file's name says; Not_Packed_So for none this unit reads.
   function Packing_Of (Name : String) return Packing is
      Extension : constant String := Files.File_Types.Normalized_Extension_Of (Name);
   begin
      return
        (if Extension = "tar" then Plain
         elsif Extension in "gz" | "tgz" then Gzipped
         elsif Extension in "zst" | "tzst" then Zstandard_Packed
         elsif Extension in "bz2" | "tbz2" | "tbz" then Bzip2_Packed
         elsif Extension in "xz" | "txz" then Xz_Packed
         else Not_Packed_So);
   end Packing_Of;

   function Is_Compressed_Or_Tar (Name : String) return Boolean is (Packing_Of (Name) /= Not_Packed_So);

   --  Whether the ending of a name this unit reads is a tar's own.
   function Ends_As_Tar (Name : String) return Boolean is
     (Files.File_Types.Normalized_Extension_Of (Name) in "tar" | "tgz" | "tzst" | "tbz2" | "tbz" | "txz");

   --  Whether a file by a name this unit reads holds a tar.
   function Holds_Tar (Name : String) return Boolean is
     (Ends_As_Tar (Name)
      or else Files.File_Types.Normalized_Extension_Of (Files.Name_Parts.Stem_Of (Name)) = "tar");

   function Content_Name (Name : String) return String is
      Stem : constant String := Files.Name_Parts.Stem_Of (Name);
   begin
      return
        (if not Ends_As_Tar (Name) and then Holds_Tar (Name)
         then Files.Name_Parts.Stem_Of (Stem)
         else Stem);
   end Content_Name;

   --  An entry's path below the folder it is extracted into, as its
   --  catalogue lists it: zlib's reading of an archive's names, with no
   --  leading "./" and no trailing '/'. "" for the folder itself.
   function Member_Path (Stored : String) return String is
      Path  : constant String := Zlib.Entry_Path_Name (Stored);
      First : Positive := Path'First;
      Last  : Natural := Path'Last;
   begin
      while First < Last and then Path (First .. First + 1) = "./" loop
         First := First + 2;
      end loop;
      while Last >= First and then Path (Last) = '/' loop
         Last := Last - 1;
      end loop;
      return (if Path (First .. Last) = "." then "" else Path (First .. Last));
   end Member_Path;

   function Stays_Below (Link_Name, Target : String) return Boolean is
      Depth : constant Natural := Ada.Strings.Fixed.Count (Link_Name, "/");
      First : Positive := Target'First;
      Last  : Natural := Target'Last;
      Up    : Natural := 0;
   begin
      if Target = "" or else Target (Target'First) = '/' then
         return False;
      end if;
      while Last > First and then Target (Last) = '/' loop
         Last := Last - 1;
      end loop;
      loop
         if Target (First .. Last) in "." | "" then
            return Up <= Depth;
         elsif Target (First .. Last) = ".." then
            return Up + 1 <= Depth;
         elsif Last - First >= 2 and then Target (First .. First + 1) = "./" then
            First := First + 2;
         elsif Last - First >= 3 and then Target (First .. First + 2) = "../" then
            First := First + 3;
            Up := Up + 1;
         else
            --  Only names from here on: a ".." after one could climb from
            --  wherever another link by that name leads.
            return Up <= Depth and then Zlib.Safe_Entry_Path (Target (First .. Last));
         end if;
      end loop;
   end Stays_Below;

   ----------------------------------------------------------------------
   --  Writing
   ----------------------------------------------------------------------

   --  Where tarlib writes the tar: compressed into an open file.
   type Compressing_Sink is limited new Tarlib.Outputs.Output_Sink with record
      Archive : Unbounded_String;
      File    : GNAT.OS_Lib.File_Descriptor := GNAT.OS_Lib.Invalid_FD;
      Filter  : Zlib.Zstd_Filter;
      Output  : Chunk;
      Unasked : Natural := Poll_Bytes;
   end record;

   overriding procedure Write
     (Sink   : in out Compressing_Sink;
      Data   : Ada.Streams.Stream_Element_Array;
      Result : out Tarlib.Errors.Status);

   --  Write the first Count bytes of the sink's output; False when the file
   --  does not take them all.
   function Put_Output (Sink : Compressing_Sink'Class; Count : Natural) return Boolean is
     (Count = 0
      or else GNAT.OS_Lib.Write (Sink.File, Sink.Output (Sink.Output'First)'Address, Count) = Count);

   overriding procedure Write
     (Sink   : in out Compressing_Sink;
      Data   : Ada.Streams.Stream_Element_Array;
      Result : out Tarlib.Errors.Status)
   is
      Input : Zlib.Byte_Array (1 .. Data'Length);
      First : Positive := 1;
      Consumed, Produced : Natural;
   begin
      Result := (Code => Tarlib.Errors.Output_Failure);
      for I in Input'Range loop
         Input (I) := Zlib.Byte (Data (Data'First + Ada.Streams.Stream_Element_Offset (I - 1)));
      end loop;
      while First <= Input'Last loop
         Zlib.Zstd_Translate (Sink.Filter, Input (First .. Input'Last), Consumed, Sink.Output, Produced);
         if not Put_Output (Sink, Produced) then
            return;
         end if;
         First := First + Consumed;
      end loop;
      Count_Work (To_String (Sink.Archive), Sink.Unasked, Data'Length);
      Result := Tarlib.Errors.OK;
   end Write;

   --  End the compressed stream; False when its last bytes are not written.
   function Finished (Sink : in out Compressing_Sink) return Boolean is
      Produced : Natural;
   begin
      while not Zlib.Zstd_Stream_End (Sink.Filter) loop
         Zlib.Zstd_Flush (Sink.Filter, Sink.Output, Produced);
         if not Put_Output (Sink, Produced) then
            return False;
         end if;
      end loop;
      return True;
   end Finished;

   Epoch : constant Ada.Calendar.Time := Ada.Calendar.Formatting.Time_Of (1970, 1, 1, 0.0, Time_Zone => 0);

   --  What the tar says of the file or folder at Path beside its name.
   function Metadata_Of (Path : String; Kind : Tarlib.Entries.Entry_Kind) return Tarlib.Entries.Metadata is
      Known : Boolean;
      Bits  : constant Natural := Hostkit.Metadata.File_Permission_Bits (Path, Known);
   begin
      return Result : Tarlib.Entries.Metadata := Tarlib.Entries.Default_Metadata (Kind) do
         if Known and then Hostkit.Metadata.Mode_Bits_Are_Native then
            Result.Mode := Tarlib.Entries.File_Mode (Bits mod 8#1000#);
         end if;
         Result.MTime := Tarlib.Entries.Timestamp
           (Files.Timing.Time_Since (Files.IO.Fs_Primitives.Modification_Time (Path), Epoch));
      end return;
   end Metadata_Of;

   procedure Write
     (Input_Paths : Files.Types.String_Vectors.Vector;
      Entry_Names : Files.Types.String_Vectors.Vector;
      Output_Path : String;
      Status      : out Zlib.Status_Code)
   is
      Sink   : aliased Compressing_Sink;
      Tar    : Tarlib.Writers.Writer;
      Result : Tarlib.Errors.Status;

      --  Add the file at Path as Name: exactly the bytes it has as it is
      --  opened, so one that changes length meanwhile fails the archive.
      procedure Add_File (Path, Name : String) is
         File  : constant GNAT.OS_Lib.File_Descriptor := Files.IO.Fs_Primitives.Open_Regular_Read (Path);
         Data  : Elements;
         Count : Integer;
      begin
         if File = GNAT.OS_Lib.Invalid_FD then
            Status := Zlib.Input_File_Error;
            return;
         end if;
         Tar.Begin_Entry
           (Name, Tarlib.Entries.Regular_File,
            Tarlib.Byte_Count (GNAT.OS_Lib.File_Length64 (File)),
            Metadata_Of (Path, Tarlib.Entries.Regular_File), Result);
         while Result.Code = Tarlib.Errors.Success loop
            Count := GNAT.OS_Lib.Read (File, Data'Address, Data'Length);
            if Count < 0 then
               Status := Zlib.Input_File_Error;
            end if;
            exit when Count <= 0;
            Tar.Write (Data (1 .. Ada.Streams.Stream_Element_Offset (Count)), Result);
         end loop;
         GNAT.OS_Lib.Close (File);
         if Status = Zlib.Ok and then Result.Code = Tarlib.Errors.Success then
            Tar.End_Entry (Result);
         end if;
      exception
         when others =>
            GNAT.OS_Lib.Close (File);
            raise;
      end Add_File;
   begin
      Status := Zlib.Ok;
      Sink.Archive := To_Unbounded_String (Output_Path);
      Sink.File := Hostkit.Regular_Files.Create_New (Output_Path, 8#666#);
      if Sink.File = GNAT.OS_Lib.Invalid_FD then
         Status := Zlib.Output_File_Error;
         return;
      end if;
      Zlib.Zstd_Init
        (Sink.Filter, Zlib.Zstd_Encode, Options => (Window_Log => Write_Window_Log, others => <>));
      Tar.Initialize (Sink, Result);
      for I in Input_Paths.First_Index .. Input_Paths.Last_Index loop
         exit when Status /= Zlib.Ok or else Result.Code /= Tarlib.Errors.Success;
         declare
            Path : constant String := To_String (Input_Paths (I));
            Name : constant String := To_String (Entry_Names (I));
         begin
            if Hostkit.Fs.Is_Link (Path) then
               Status := Zlib.Input_File_Error;
            elsif Files.IO.Fs_Primitives.Kind (Path) = Ada.Directories.Directory then
               Tar.Begin_Entry
                 (Name & "/", Tarlib.Entries.Directory, 0, Metadata_Of (Path, Tarlib.Entries.Directory), Result);
               if Result.Code = Tarlib.Errors.Success then
                  Tar.End_Entry (Result);
               end if;
            else
               Add_File (Path, Name);
            end if;
         end;
      end loop;
      if Status = Zlib.Ok and then Result.Code = Tarlib.Errors.Success then
         Tar.Finish (Result);
      end if;
      if Status = Zlib.Ok then
         if Result.Code = Tarlib.Errors.Success then
            Status := (if Finished (Sink) then Zlib.Ok else Zlib.Output_File_Error);
         else
            Files.Diagnostics.Trace (Trace_Name, "write_status=" & Result.Code'Image);
            Status :=
              (if Result.Code = Tarlib.Errors.Output_Failure then Zlib.Output_File_Error
               else Zlib.Input_File_Error);
         end if;
      end if;
      GNAT.OS_Lib.Close (Sink.File);
   exception
      when Failure : others =>
         Files.Diagnostics.Note (Failure, Trace_Name);
         Status := Outcome_Of (Failure, Otherwise => Zlib.Input_File_Error);
         GNAT.OS_Lib.Close (Sink.File);
   end Write;

   ----------------------------------------------------------------------
   --  Reading
   ----------------------------------------------------------------------

   --  What a decoder has ready for the source that asked for it.
   protected type Hand_Over is
      --  Wait until what was given before is taken, and give Data, no longer
      --  than a chunk; Wanted is False once nothing more is.
      entry Give (Data : Zlib.Byte_Array; Wanted : out Boolean);

      --  Nothing more comes, for the reason Outcome says.
      procedure Finish (Outcome : Zlib.Status_Code);

      --  Nothing more is wanted.
      procedure Stop;

      --  Wait for the next text: Count is 0 at its end, and only then does
      --  Outcome say how it came to it.
      entry Take (Into : out Chunk; Count : out Natural; Outcome : out Zlib.Status_Code);
   private
      Held    : Chunk;
      Length  : Natural := 0;
      Ended   : Boolean := False;
      Stopped : Boolean := False;
      Result  : Zlib.Status_Code := Zlib.Ok;
   end Hand_Over;

   protected body Hand_Over is
      entry Give (Data : Zlib.Byte_Array; Wanted : out Boolean) when Length = 0 or else Stopped is
      begin
         Wanted := not Stopped;
         if Wanted then
            Held (1 .. Data'Length) := Data;
            Length := Data'Length;
         end if;
      end Give;

      procedure Finish (Outcome : Zlib.Status_Code) is
      begin
         Ended := True;
         Result := Outcome;
      end Finish;

      procedure Stop is
      begin
         Stopped := True;
      end Stop;

      entry Take (Into : out Chunk; Count : out Natural; Outcome : out Zlib.Status_Code)
        when Length > 0 or else Ended is
      begin
         Count := Length;
         Outcome := (if Length = 0 then Result else Zlib.Ok);
         Into (1 .. Length) := Held (1 .. Length);
         Length := 0;
      end Take;
   end Hand_Over;

   --  A block of bzip2 or an XZ dictionary is worked on beside the stack.
   Decoder_Stack : constant := 8 * 1024 * 1024;

   --  Decodes a file that zlib reads and hands on by itself, where tarlib
   --  asks for what it wants.
   task type Decoder (Link : not null access Hand_Over) with Storage_Size => Decoder_Stack is
      entry Start (File : GNAT.OS_Lib.File_Descriptor; Packed : Handed_On; Most : Interfaces.Unsigned_64);
   end Decoder;

   task body Decoder is
      From   : GNAT.OS_Lib.File_Descriptor;
      Format : Zlib.Stream_Format;
      Limits : Zlib.Codec_Limits;
      Usage  : Zlib.Codec_Usage;
      Status : Zlib.Status_Code;
      --  Whether the file could not be read on.
      Unread : Boolean := False;

      procedure Read (Bytes : out Zlib.Byte_Array; Count : out Natural) is
         Got : constant Integer := GNAT.OS_Lib.Read (From, Bytes'Address, Bytes'Length);
      begin
         Unread := Got < 0;
         Count := Integer'Max (Got, 0);
      end Read;

      procedure Hand_On (Bytes : Zlib.Byte_Array; Continue : in out Boolean) is
         First : Positive := Bytes'First;
      begin
         while Continue and then First <= Bytes'Last loop
            declare
               Last : constant Natural := First + Natural'Min (Bytes'Last - First, Chunk_Bytes - 1);
            begin
               Link.Give (Bytes (First .. Last), Continue);
               First := Last + 1;
            end;
         end loop;
      end Hand_On;
   begin
      select
         accept Start (File : GNAT.OS_Lib.File_Descriptor; Packed : Handed_On; Most : Interfaces.Unsigned_64) do
            From := File;
            Format := (if Packed = Bzip2_Packed then Zlib.BZip2_Stream else Zlib.XZ_Stream);
            Limits.Max_Output_Bytes := Most;
         end Start;
      or
         terminate;
      end select;
      Zlib.Process_Stream (Format, False, Read'Access, Hand_On'Access, Limits, Usage, Status);
      Link.Finish (if Unread then Zlib.Input_File_Error else Status);
   exception
      when Failure : others =>
         Files.Diagnostics.Note (Failure, Trace_Name);
         Link.Finish (Outcome_Of (Failure, Otherwise => Zlib.Invalid_Header));
   end Decoder;

   type Hand_Over_Access is access Hand_Over;
   type Decoder_Access is access Decoder;
   procedure Free is new Ada.Unchecked_Deallocation (Hand_Over, Hand_Over_Access);
   procedure Free is new Ada.Unchecked_Deallocation (Decoder, Decoder_Access);

   --  Where tarlib reads the tar from: a file, decoded as asked.
   type Decoding_Source is limited new Tarlib.Inputs.Input_Source with record
      Archive     : Unbounded_String;
      File        : GNAT.OS_Lib.File_Descriptor := GNAT.OS_Lib.Invalid_FD;
      Packed      : Packing := Zstandard_Packed;
      Filter      : Zlib.Zstd_Filter;
      Unzip       : Zlib.Filter_Type;
      --  For a packing that is handed on, which Input then holds decoded.
      Link        : Hand_Over_Access;
      Worker      : Decoder_Access;
      Input       : Chunk;
      --  What of Input is not decoded yet.
      First       : Positive := 1;
      Last        : Natural := 0;
      File_Ended  : Boolean := False;
      Unasked     : Natural := Poll_Bytes;
      --  When to give up, and what was decoded.
      Ends        : Ada.Real_Time.Time := Ada.Real_Time.Time_Last;
      Decoded     : Interfaces.Unsigned_64 := 0;
      Most        : Interfaces.Unsigned_64 := Interfaces.Unsigned_64'Last;
   end record;

   overriding procedure Read
     (Source : in out Decoding_Source;
      Data   : out Ada.Streams.Stream_Element_Array;
      Last   : out Ada.Streams.Stream_Element_Offset;
      Result : out Tarlib.Errors.Status);

   --  Decode into Data until it is full or the stream ends, Last saying how
   --  far. A damaged stream raises Zlib.Zlib_Error.
   overriding procedure Read
     (Source : in out Decoding_Source;
      Data   : out Ada.Streams.Stream_Element_Array;
      Last   : out Ada.Streams.Stream_Element_Offset;
      Result : out Tarlib.Errors.Status)
   is
      Output : Zlib.Byte_Array (1 .. Integer'Min (Data'Length, Chunk_Bytes));
      Count  : Integer;
      Consumed, Produced : Natural;

      --  Fill the input anew: how long it is, 0 at its end, negative when it
      --  cannot be read.
      function Next_Input return Integer is
         Outcome : Zlib.Status_Code;
      begin
         if Source.Packed not in Handed_On then
            return GNAT.OS_Lib.Read (Source.File, Source.Input'Address, Source.Input'Length);
         end if;
         return Length : Integer do
            Source.Link.Take (Source.Input, Length, Outcome);
            if Outcome = Zlib.Input_File_Error then
               raise Ada.IO_Exceptions.Device_Error;
            elsif Outcome /= Zlib.Ok then
               raise Zlib.Zlib_Error with Outcome'Image;
            end if;
         end return;
      end Next_Input;

      --  Whether nothing more is to come of the file.
      function Is_Ended return Boolean is
        (case Source.Packed is
            when Plain | Handed_On => Source.File_Ended,
            when Gzipped           => Zlib.Stream_End (Source.Unzip),
            when Zstandard_Packed  => Zlib.Zstd_Stream_End (Source.Filter),
            when Not_Packed_So     => True);

      --  Decode what was read and not used yet into Into.
      procedure Translate (Into : out Zlib.Byte_Array; Used, Made : out Natural) is
         Waiting : constant Natural := Source.Last - Source.First + 1;
      begin
         case Source.Packed is
            when Plain | Handed_On =>
               Used := Natural'Min (Waiting, Into'Length);
               Made := Used;
               Into (Into'First .. Into'First + Made - 1) :=
                 Source.Input (Source.First .. Source.First + Used - 1);
            when Gzipped =>
               declare
                  use Ada.Streams;
                  --  No more than may be used: a tar is asked for in small
                  --  blocks, and each call copies what it is handed.
                  Given     : constant Natural := Natural'Min (Waiting, Into'Length);
                  From      : Stream_Element_Array (1 .. Stream_Element_Offset (Given));
                  To        : Stream_Element_Array (1 .. Stream_Element_Offset (Into'Length));
                  From_Last : Stream_Element_Offset;
                  To_Last   : Stream_Element_Offset;
               begin
                  for I in From'Range loop
                     From (I) := Stream_Element (Source.Input (Source.First + Natural (I) - 1));
                  end loop;
                  Zlib.Translate
                    (Source.Unzip, From, From_Last, To, To_Last,
                     Flush => (if Source.File_Ended and then Given = Waiting then Zlib.Finish else Zlib.No_Flush));
                  for I in 1 .. To_Last loop
                     Into (Into'First + Natural (I) - 1) := Zlib.Byte (To (I));
                  end loop;
                  --  Nothing given, zlib names no element as the last.
                  Used := (if Given = 0 then 0 else Natural (From_Last));
                  Made := Natural (To_Last);
               end;
            when Zstandard_Packed =>
               Zlib.Zstd_Translate
                 (Source.Filter,
                  Source.Input (Source.First .. Source.Last), Used, Into, Made,
                  Flush => (if Source.File_Ended then Zlib.Finish else Zlib.No_Flush));
            when Not_Packed_So =>
               Used := 0;
               Made := 0;
         end case;
      end Translate;
   begin
      Data := [others => 0];
      Last := Data'First - 1;
      Result := Tarlib.Errors.OK;
      while Last < Data'Last and then not Is_Ended loop
         if Source.First > Source.Last and then not Source.File_Ended then
            Count := Next_Input;
            if Count < 0 then
               Result := (Code => Tarlib.Errors.Input_Failure);
               return;
            end if;
            Source.First := 1;
            Source.Last := Count;
            Source.File_Ended := Count = 0;
         end if;
         Translate (Output (1 .. Integer'Min (Output'Length, Integer (Data'Last - Last))), Consumed, Produced);
         if Source.File_Ended and then Consumed = 0 and then Produced = 0 and then not Is_Ended then
            raise Zlib.Zlib_Error with Zlib.Status_Code'Image (Zlib.Unexpected_End_Of_Input);
         end if;
         Source.First := Source.First + Consumed;
         for I in 1 .. Produced loop
            Last := Last + 1;
            Data (Last) := Ada.Streams.Stream_Element (Output (I));
         end loop;
         Count_Work (To_String (Source.Archive), Source.Unasked, Produced);
         Source.Decoded := Source.Decoded + Interfaces.Unsigned_64 (Produced);
         if Source.Decoded > Source.Most or else Ada.Real_Time.Clock >= Source.Ends then
            raise Work_Cancelled;
         end if;
      end loop;
   end Read;

   --  Open Path to be decoded, no further than an extraction accepts of an
   --  archive its size; False when it cannot be opened.
   function Opened (Source : in out Decoding_Source; Path : String) return Boolean is
   begin
      Source.Archive := To_Unbounded_String (Path);
      Source.File := Files.IO.Fs_Primitives.Open_Regular_Read_Following_Links (Path);
      if Source.File = GNAT.OS_Lib.Invalid_FD then
         return False;
      end if;
      Source.Packed := Packing_Of (Files.Name_Parts.Leaf_Of (Path));
      Source.Most := Files.Operations.Archives.Extraction.Largest_Expansion
        (Interfaces.Unsigned_64 (GNAT.OS_Lib.File_Length64 (Source.File)));
      case Source.Packed is
         when Plain | Not_Packed_So =>
            null;
         when Gzipped =>
            Zlib.Inflate_Init (Source.Unzip, Zlib.GZip);
         when Zstandard_Packed =>
            Zlib.Zstd_Init
              (Source.Filter, Zlib.Zstd_Decode,
               Max_Window_Bytes => Max_Read_Window,
               Max_Output_Bytes => Source.Most);
         when Handed_On =>
            Source.Link := new Hand_Over;
            Source.Worker := new Decoder (Source.Link);
            Source.Worker.Start (Source.File, Source.Packed, Source.Most);
      end case;
      return True;
   end Opened;

   procedure Close (Source : in out Decoding_Source) is
   begin
      --  The decoder reads the file: it has to end first.
      if Source.Worker /= null then
         Source.Link.Stop;
         while not Source.Worker'Terminated loop
            delay 0.001;
         end loop;
         Free (Source.Worker);
         Free (Source.Link);
      end if;
      if Source.File /= GNAT.OS_Lib.Invalid_FD then
         GNAT.OS_Lib.Close (Source.File);
         Source.File := GNAT.OS_Lib.Invalid_FD;
      end if;
   end Close;

   --  Read Source to its end, so its checksum is checked, and give the
   --  bytes to Take; Take answers False to stop.
   procedure Drain
     (Source : in out Decoding_Source;
      Take   : not null access function (Data : Ada.Streams.Stream_Element_Array) return Boolean;
      Status : out Zlib.Status_Code)
   is
      Data   : Elements;
      Last   : Ada.Streams.Stream_Element_Offset;
      Result : Tarlib.Errors.Status;
   begin
      Status := Zlib.Ok;
      loop
         Source.Read (Data, Last, Result);
         if Result.Code /= Tarlib.Errors.Success then
            Status := Zlib.Input_File_Error;
            return;
         end if;
         exit when Last < Data'First;
         if not Take (Data (Data'First .. Last)) then
            Status := Zlib.Output_File_Error;
            return;
         end if;
      end loop;
   end Drain;

   --  What a tar's failure is to the caller.
   function Status_Of (Code : Tarlib.Errors.Status_Code) return Zlib.Status_Code is
     (case Code is
         when Tarlib.Errors.Success            => Zlib.Ok,
         when Tarlib.Errors.Input_Failure      => Zlib.Input_File_Error,
         --  A path tarlib will not hand out: absolute, climbing, too long.
         when Tarlib.Errors.Invalid_Path | Tarlib.Errors.Path_Too_Long
            | Tarlib.Errors.Invalid_Entry_Kind => Zlib.Output_File_Error,
         when others                           => Zlib.Invalid_Header);

   type Member_Action is (Next_Member, Stop_Here);

   --  Go through the tar in Path, calling Visit at each entry, before its
   --  content is read, until it says stop; then read the archive to its end.
   procedure Walk
     (Path   : String;
      Visit  : not null access function
        (Tar  : in out Tarlib.Readers.Reader;
         Info : Tarlib.Readers.Entry_Info) return Member_Action;
      Status : out Zlib.Status_Code;
      Ends   : Ada.Real_Time.Time := Ada.Real_Time.Time_Last)
   is
      Source    : aliased Decoding_Source;
      Tar       : Tarlib.Readers.Reader;
      Info      : Tarlib.Readers.Entry_Info;
      Has_Entry : Boolean;
      Result    : Tarlib.Errors.Status;

      function Ignore (Data : Ada.Streams.Stream_Element_Array) return Boolean is
         pragma Unreferenced (Data);
      begin
         return True;
      end Ignore;
   begin
      if not Opened (Source, Path) then
         Status := Zlib.Input_File_Error;
         return;
      end if;
      Source.Ends := Ends;
      Tar.Initialize (Source, Result);
      loop
         exit when Result.Code /= Tarlib.Errors.Success;
         Tar.Next_Entry (Info, Has_Entry, Result);
         exit when Result.Code /= Tarlib.Errors.Success;
         if not Has_Entry then
            Drain (Source, Ignore'Access, Status);
            Close (Source);
            return;
         elsif Visit (Tar, Info) = Stop_Here then
            Status := Zlib.Ok;
            Close (Source);
            return;
         end if;
      end loop;
      Files.Diagnostics.Trace (Trace_Name, "tar_status=" & Result.Code'Image & ",archive=" & Path);
      Status := Status_Of (Result.Code);
      Close (Source);
   exception
      when others =>
         Close (Source);
         raise;
   end Walk;

   --  What is made of an entry.
   type Member_Kind is (File_Member, Folder_Member, Link_Member, Hard_Link_Member, Special_Member, Note_Member);

   --  An old tar marks a folder by its name's '/' alone.
   function Kind_Of (Info : Tarlib.Readers.Entry_Info) return Member_Kind is
      Path : constant String := Tarlib.Readers.Path (Info);
   begin
      return
        (case Tarlib.Readers.Kind (Info) is
            when Tarlib.Entries.Regular_File | Tarlib.Entries.GNU_Sparse =>
              (if Path /= "" and then Path (Path'Last) = '/' then Folder_Member else File_Member),
            when Tarlib.Entries.Directory | Tarlib.Entries.Incremental_Dump => Folder_Member,
            when Tarlib.Entries.Symbolic_Link => Link_Member,
            when Tarlib.Entries.Hard_Link => Hard_Link_Member,
            when Tarlib.Entries.Character_Device | Tarlib.Entries.Block_Device | Tarlib.Entries.FIFO
               | Tarlib.Entries.Multi_Volume => Special_Member,
            when Tarlib.Entries.PAX_Extended_Header | Tarlib.Entries.PAX_Global_Header
               | Tarlib.Entries.GNU_Long_Name | Tarlib.Entries.GNU_Long_Link
               | Tarlib.Entries.Volume_Label => Note_Member);
   end Kind_Of;

   package Entry_Vectors is new Ada.Containers.Vectors (Positive, Zlib.Archive_Entry, Zlib."=");

   function List
     (Path     : String;
      Status   : out Zlib.Status_Code;
      For_Time : Duration := Duration'Last) return Zlib.Archive_Entry_Array
   is
      Found : Entry_Vectors.Vector;
      Ends  : constant Ada.Real_Time.Time :=
        (if For_Time = Duration'Last then Ada.Real_Time.Time_Last
         else Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (For_Time));

      procedure Add (Name : String; Size : Interfaces.Unsigned_64; Is_Folder : Boolean) is
      begin
         Found.Append
           (Zlib.Archive_Entry'
              (Name              => To_Unbounded_String (Name & (if Is_Folder then "/" else "")),
               Is_Directory      => Is_Folder,
               Uncompressed_Size => Size,
               Compressed_Size   =>
                 (if Found.Is_Empty then Interfaces.Unsigned_64 (Files.IO.Fs_Primitives.Size (Path)) else 0),
               others            => <>));
      end Add;

      function Add_Member
        (Tar  : in out Tarlib.Readers.Reader;
         Info : Tarlib.Readers.Entry_Info) return Member_Action
      is
         pragma Unreferenced (Tar);
         Kind : constant Member_Kind := Kind_Of (Info);
         Name : constant String := Member_Path (Tarlib.Readers.Path (Info));
      begin
         --  The folder itself ("./") is there already; a file with no name
         --  is listed, to be refused.
         if Kind not in Special_Member | Note_Member and then not (Kind = Folder_Member and then Name = "") then
            Add
              (Name,
               (if Kind = File_Member then Tarlib.Readers.Sparse_Logical_Size (Info) else 0),
               Is_Folder => Kind = Folder_Member);
         end if;
         return
           (if Natural (Found.Length) > Files.Operations.Archives.Extraction.Max_Entries
            then Stop_Here else Next_Member);
      end Add_Member;

      --  A single compressed file's catalogue: its one entry, as long as
      --  what is decoded.
      procedure Measure is
         Source : Decoding_Source;
         Total  : Interfaces.Unsigned_64 := 0;

         function Count (Data : Ada.Streams.Stream_Element_Array) return Boolean is
         begin
            Total := Total + Interfaces.Unsigned_64 (Data'Length);
            return True;
         end Count;
      begin
         if not Opened (Source, Path) then
            Status := Zlib.Input_File_Error;
            return;
         end if;
         Source.Ends := Ends;
         Drain (Source, Count'Access, Status);
         Close (Source);
         Add (Content_Name (Files.Name_Parts.Leaf_Of (Path)), Total, Is_Folder => False);
      exception
         when others =>
            Close (Source);
            raise;
      end Measure;
   begin
      if Holds_Tar (Files.Name_Parts.Leaf_Of (Path)) then
         Walk (Path, Add_Member'Access, Status, Ends);
      else
         Measure;
      end if;
      return [for I in 1 .. Natural (Found.Length) => Found (I)];
   exception
      when Failure : others =>
         Files.Diagnostics.Note (Failure, Trace_Name);
         Status := Outcome_Of (Failure, Otherwise => Zlib.Input_File_Error);
         return
           (if Status = Zlib.Cancelled then [for I in 1 .. Natural (Found.Length) => Found (I)]
            else [1 .. 0 => <>]);
   end List;

   type Link_Record is record
      Name, Target : Unbounded_String;
   end record;
   package Link_Vectors is new Ada.Containers.Vectors (Positive, Link_Record);

   procedure Extract
     (Path      : String;
      Directory : String;
      Left_Out  : out Natural;
      Status    : out Zlib.Status_Code;
      Only      : String := "")
   is
      Links, Hard_Links : Link_Vectors.Vector;
      Made_Parent       : Unbounded_String;
      Failed            : Zlib.Status_Code := Zlib.Ok;

      --  Where Name, a checked member path, is extracted.
      function Place_Of (Name : String) return String is (Hostkit.Fs.Join (Directory, Name));

      --  The folders Name lies in, made if the archive did not list them.
      procedure Make_Parents (Name : String) is
         Slash : constant Natural := Ada.Strings.Fixed.Index (Name, "/", Ada.Strings.Backward);
      begin
         if Slash > 0 and then Made_Parent /= Name (Name'First .. Slash - 1) then
            Made_Parent := To_Unbounded_String (Name (Name'First .. Slash - 1));
            Files.IO.Fs_Primitives.Create_Path (Place_Of (To_String (Made_Parent)));
         end if;
      end Make_Parents;

      --  Make the new file Name of what Fill puts into it.
      procedure Make_File
        (Name     : String;
         May_Run  : Boolean;
         Fill     : not null access procedure (File : GNAT.OS_Lib.File_Descriptor))
      is
         File   : GNAT.OS_Lib.File_Descriptor;
         Closed : Boolean;
      begin
         Make_Parents (Name);
         File := Hostkit.Regular_Files.Create_New (Place_Of (Name), (if May_Run then 8#777# else 8#666#));
         if File = GNAT.OS_Lib.Invalid_FD then
            Failed := Zlib.Output_File_Error;
            return;
         end if;
         begin
            Fill (File);
         exception
            when others =>
               GNAT.OS_Lib.Close (File);
               raise;
         end;
         GNAT.OS_Lib.Close (File, Closed);
         if not Closed and then Failed = Zlib.Ok then
            Failed := Zlib.Output_File_Error;
         end if;
      end Make_File;

      function Put (File : GNAT.OS_Lib.File_Descriptor; Data : Ada.Streams.Stream_Element_Array) return Boolean is
        (Data'Length = 0 or else GNAT.OS_Lib.Write (File, Data'Address, Data'Length) = Data'Length);

      function Extract_Member
        (Tar  : in out Tarlib.Readers.Reader;
         Info : Tarlib.Readers.Entry_Info) return Member_Action
      is
         Name : constant String := Member_Path (Tarlib.Readers.Path (Info));

         procedure Fill (File : GNAT.OS_Lib.File_Descriptor) is
            Data   : Elements;
            Last   : Ada.Streams.Stream_Element_Offset;
            Result : Tarlib.Errors.Status;
         begin
            loop
               Tar.Read (Data, Last, Result);
               if Result.Code /= Tarlib.Errors.Success then
                  Failed := Status_Of (Result.Code);
                  return;
               end if;
               exit when Last < Data'First;
               if not Put (File, Data (Data'First .. Last)) then
                  Failed := Zlib.Output_File_Error;
                  return;
               end if;
            end loop;
         end Fill;
      begin
         if Only /= "" and then Name /= Only
           and then (Name'Length <= Only'Length + 1
                     or else Ada.Strings.Fixed.Head (Name, Only'Length + 1) /= Only & "/")
         then
            return Next_Member;
         end if;
         case Kind_Of (Info) is
            when File_Member | Link_Member | Hard_Link_Member | Folder_Member =>
               if Name = "" and then Kind_Of (Info) = Folder_Member then
                  return Next_Member;
               elsif not Zlib.Safe_Entry_Path (Name) then
                  --  The catalogue's check refused it; the archive has
                  --  changed since.
                  Failed := Zlib.Invalid_Header;
                  return Stop_Here;
               end if;
            when Special_Member =>
               Left_Out := Left_Out + 1;
               return Next_Member;
            when Note_Member =>
               return Next_Member;
         end case;
         case Kind_Of (Info) is
            when File_Member =>
               Make_File
                 (Name,
                  May_Run => (Tarlib.Readers.Metadata (Info).Mode and Owner_May_Run) /= 0,
                  Fill    => Fill'Access);
               if Failed = Zlib.Ok then
                  declare
                     Modified : constant Long_Long_Integer :=
                       Long_Long_Integer (Tarlib.Readers.Metadata (Info).MTime);
                  begin
                     --  A time the volume cannot hold leaves the file new.
                     if Modified > 0
                       and then not Hostkit.Metadata.Set_File_Times (Place_Of (Name), Modified, Modified)
                     then
                        Files.Diagnostics.Trace (Trace_Name, "time_not_set=" & Name);
                     end if;
                  end;
               end if;
            when Folder_Member =>
               Files.IO.Fs_Primitives.Create_Path (Place_Of (Name));
            when Link_Member =>
               Links.Append
                 (Link_Record'(To_Unbounded_String (Name), To_Unbounded_String (Tarlib.Readers.Link_Path (Info))));
            when Hard_Link_Member =>
               Hard_Links.Append
                 (Link_Record'
                    (To_Unbounded_String (Name),
                     To_Unbounded_String (Member_Path (Tarlib.Readers.Link_Path (Info)))));
            when Special_Member | Note_Member =>
               null;
         end case;
         return (if Failed = Zlib.Ok then Next_Member else Stop_Here);
      end Extract_Member;

      --  Make the links the archive holds, the hard ones first, while no
      --  symbolic link can lead one elsewhere.
      procedure Make_Links is
      begin
         for Link of Hard_Links loop
            declare
               Name   : constant String := To_String (Link.Name);
               Target : constant String := To_String (Link.Target);
            begin
               Make_Parents (Name);
               if not Zlib.Safe_Entry_Path (Target)
                 or else not Files.IO.Fs_Primitives.File_Exists (Place_Of (Target))
                 or else not Hostkit.Fs.Create_Hard_Link (Place_Of (Target), Place_Of (Name))
               then
                  Left_Out := Left_Out + 1;
               end if;
            end;
         end loop;
         --  Every folder first: none is then made through a link.
         for Link of Links loop
            Make_Parents (To_String (Link.Name));
         end loop;
         for Link of Links loop
            declare
               Name   : constant String := To_String (Link.Name);
               Target : constant String := To_String (Link.Target);
            begin
               if not Stays_Below (Name, Target) or else not Hostkit.Fs.Create_Link (Target, Place_Of (Name)) then
                  Left_Out := Left_Out + 1;
               end if;
            end;
         end loop;
      end Make_Links;

      procedure Extract_Single is
         Source : Decoding_Source;

         procedure Fill (File : GNAT.OS_Lib.File_Descriptor) is
            function Take (Data : Ada.Streams.Stream_Element_Array) return Boolean is (Put (File, Data));
         begin
            Drain (Source, Take'Access, Failed);
         end Fill;
      begin
         if not Opened (Source, Path) then
            Failed := Zlib.Input_File_Error;
            return;
         end if;
         Make_File (Content_Name (Files.Name_Parts.Leaf_Of (Path)), May_Run => False, Fill => Fill'Access);
         Close (Source);
      exception
         when others =>
            Close (Source);
            raise;
      end Extract_Single;
   begin
      Left_Out := 0;
      Status := Zlib.Ok;
      if Holds_Tar (Files.Name_Parts.Leaf_Of (Path)) then
         Walk (Path, Extract_Member'Access, Status);
         if Status = Zlib.Ok and then Failed = Zlib.Ok then
            Make_Links;
         end if;
      else
         Extract_Single;
      end if;
      if Failed /= Zlib.Ok then
         Status := Failed;
      end if;
   exception
      when Failure : others =>
         Files.Diagnostics.Note (Failure, Trace_Name);
         Status := Outcome_Of (Failure, Otherwise => Zlib.Output_File_Error);
   end Extract;

end Files.Operations.Archives.Tars;
