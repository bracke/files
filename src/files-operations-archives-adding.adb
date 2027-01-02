with Ada.Streams.Stream_IO;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Interfaces;

with Files.Diagnostics;
with Files.IO.Fs_Primitives;
with Files.Operations.Archives.Extraction;
with Files.Operations.Archives.Tars;
with Files.Operations.Archives.Writing;
with Hostkit.Fs;

package body Files.Operations.Archives.Adding is
   use Ada.Streams;
   use Ada.Strings.Unbounded;
   use type Interfaces.Unsigned_32;
   use type Zlib.Status_Code;

   Trace_Name : constant String := "Files.Operations.Archives.Adding";

   --  What the archive holds, as the unit that reads its format lists it.
   function Listed (Archive : String; Format : Archive_Format; Status : out Zlib.Status_Code)
                    return Zlib.Archive_Entry_Array is
     (if Format in Tar_Format then Files.Operations.Archives.Tars.List (Archive, Status)
      else Zlib.List_Archive_File_Entries (Archive, "", Status));

   function Top_Names
     (Archive : String;
      Format  : Archive_Format;
      Status  : out Zlib.Status_Code) return Files.Types.String_Sets.Set
   is
      Result : Files.Types.String_Sets.Set;
   begin
      for Item of Listed (Archive, Format, Status) loop
         declare
            Path  : constant String := Zlib.Entry_Path_Name (To_String (Item.Name));
            From  : constant Positive :=
              (if Path'Length > 2 and then Path (Path'First .. Path'First + 1) = "./" then Path'First + 2
               else Path'First);
            Slash : constant Natural := Ada.Strings.Fixed.Index (Path (From .. Path'Last), "/");
         begin
            Result.Include (Path (From .. (if Slash = 0 then Path'Last else Slash - 1)));
         end;
      end loop;
      return Result;
   end Top_Names;

   ----------------------------------------------------------------------
   --  ZIP
   ----------------------------------------------------------------------

   --  The record a ZIP ends with, and where it names the list of what the
   --  archive holds (its entries, their bytes, where they begin).
   End_Bytes      : constant := 22;
   Most_Comment   : constant := 65_535;
   End_Mark       : constant := 16#0605_4B50#;
   This_Disk      : constant := 4;
   List_Disk      : constant := 6;
   Disk_Count     : constant := 8;
   Entry_Count    : constant := 10;
   List_Bytes     : constant := 12;
   List_Place     : constant := 16;
   Comment_Length : constant := 20;

   --  One entry of that list.
   Entry_Bytes    : constant := 46;
   Entry_Mark     : constant := 16#0201_4B50#;
   Name_Length    : constant := 28;
   Extra_Length   : constant := 30;
   Note_Length    : constant := 32;
   Header_Place   : constant := 42;

   --  What these fields cannot say goes into records this unit does not
   --  write: their largest value stands for it.
   Most_Entries : constant := 65_534;
   Most_Bytes   : constant := 16#FFFF_FFFE#;

   --  The longest list of entries that is held at once.
   Most_List_Bytes : constant := 64 * 1024 * 1024;

   Copy_Bytes : constant := 64 * 1024;

   function Value_16 (Data : Stream_Element_Array; At_Byte : Stream_Element_Offset) return Interfaces.Unsigned_32 is
     (Interfaces.Unsigned_32 (Data (Data'First + At_Byte))
      + Interfaces.Unsigned_32 (Data (Data'First + At_Byte + 1)) * 2**8);

   function Value_32 (Data : Stream_Element_Array; At_Byte : Stream_Element_Offset) return Interfaces.Unsigned_32 is
     (Value_16 (Data, At_Byte) + Value_16 (Data, At_Byte + 2) * 2**16);

   procedure Put_16 (Data : in out Stream_Element_Array; At_Byte : Stream_Element_Offset; Value : Natural) is
   begin
      Data (Data'First + At_Byte) := Stream_Element (Value mod 2**8);
      Data (Data'First + At_Byte + 1) := Stream_Element (Value / 2**8 mod 2**8);
   end Put_16;

   procedure Put_32
     (Data : in out Stream_Element_Array; At_Byte : Stream_Element_Offset; Value : Interfaces.Unsigned_32) is
   begin
      Put_16 (Data, At_Byte, Natural (Value mod 2**16));
      Put_16 (Data, At_Byte + 2, Natural (Value / 2**16));
   end Put_32;

   --  A plain ZIP opened to be read: where its list begins and how long it is.
   type Zip_Source is limited record
      File    : Stream_IO.File_Type;
      Entries : Natural := 0;
      Place   : Stream_Element_Offset := 0;
      Length  : Stream_Element_Offset := 0;
      Comment : Unbounded_String;
   end record;

   --  Fill Data from File, whatever the reads come to; End_Error when it ends
   --  before.
   procedure Read_Whole (File : Stream_IO.File_Type; Data : out Stream_Element_Array) is
      Last : Stream_Element_Offset := Data'First - 1;
      Next : Stream_Element_Offset;
   begin
      while Last < Data'Last loop
         Next := Last;
         Stream_IO.Read (File, Data (Last + 1 .. Data'Last), Last);
         if Last = Next then
            raise Stream_IO.End_Error;
         end if;
      end loop;
   end Read_Whole;

   --  Open the ZIP at Path; Is_Plain is False for one that is no plain ZIP:
   --  too large for it, in several parts, or with something before it or
   --  beside its list.
   procedure Open (Source : in out Zip_Source; Path : String; Is_Plain : out Boolean) is
      Size : Stream_Element_Offset;
   begin
      Is_Plain := False;
      Hostkit.Fs.Open_Stream (Source.File, Stream_IO.In_File, Path);
      Size := Stream_Element_Offset (Stream_IO.Size (Source.File));
      if Size < End_Bytes then
         return;
      end if;
      declare
         type Tail_Access is access Stream_Element_Array;
         for Tail_Access'Storage_Size use End_Bytes + Most_Comment + 64;
         Length : constant Stream_Element_Offset :=
           Stream_Element_Offset'Min (Size, End_Bytes + Most_Comment);
         Tail   : constant Tail_Access := new Stream_Element_Array (1 .. Length);
      begin
         Stream_IO.Set_Index (Source.File, Stream_IO.Positive_Count (Size - Length + 1));
         Read_Whole (Source.File, Tail.all);
         for First in reverse 1 .. Length - End_Bytes + 1 loop
            declare
               Record_Of : constant Stream_Element_Array := Tail (First .. Length);
               Comment   : Stream_Element_Offset;
            begin
               if Value_32 (Record_Of, 0) = End_Mark then
                  Comment := Stream_Element_Offset (Value_16 (Record_Of, Comment_Length));
                  if Record_Of'Length = End_Bytes + Comment then
                     Source.Entries := Natural (Value_16 (Record_Of, Entry_Count));
                     Source.Place := Stream_Element_Offset (Value_32 (Record_Of, List_Place));
                     Source.Length := Stream_Element_Offset (Value_32 (Record_Of, List_Bytes));
                     Is_Plain :=
                       Value_16 (Record_Of, This_Disk) = 0
                       and then Value_16 (Record_Of, List_Disk) = 0
                       and then Value_16 (Record_Of, Disk_Count) = Value_16 (Record_Of, Entry_Count)
                       and then Source.Entries <= Most_Entries
                       and then Source.Length <= Most_List_Bytes
                       and then Source.Place + Source.Length = Size - Length + First - 1;
                     for Value of Record_Of (First + End_Bytes .. Length) loop
                        Append (Source.Comment, Character'Val (Value));
                     end loop;
                     return;
                  end if;
               end if;
            end;
         end loop;
      end;
   end Open;

   procedure Close (Source : in out Zip_Source) is
   begin
      if Stream_IO.Is_Open (Source.File) then
         Stream_IO.Close (Source.File);
      end if;
   end Close;

   --  Move where each of the Count entries in List says its file lies by
   --  Shift; False for a list that is not that many entries exactly.
   function Moved
     (List : in out Stream_Element_Array; Count : Natural; Shift : Interfaces.Unsigned_32) return Boolean
   is
      First : Stream_Element_Offset := List'First;
   begin
      for I in 1 .. Count loop
         if List'Last - First + 1 < Entry_Bytes
           or else Value_32 (List (First .. List'Last), 0) /= Entry_Mark
         then
            return False;
         end if;
         declare
            One   : Stream_Element_Array renames List (First .. List'Last);
            Place : constant Interfaces.Unsigned_32 := Value_32 (One, Header_Place);
         begin
            if Place > Most_Bytes - Shift then
               return False;
            end if;
            Put_32 (One, Header_Place, Place + Shift);
            First := First + Entry_Bytes
              + Stream_Element_Offset
                  (Value_16 (One, Name_Length) + Value_16 (One, Extra_Length) + Value_16 (One, Note_Length));
         end;
      end loop;
      return First = List'Last + 1;
   end Moved;

   --  The old files' bytes, the new ones', the old list, the new one, and
   --  the record that names both as one.
   procedure Join_Zips (Archive, Added, Output_Path : String; Status : out Zlib.Status_Code) is
      Old, More : Zip_Source;
      Output    : Stream_IO.File_Type;
      Old_Plain, More_Plain : Boolean;

      --  Copy what comes before the list of Source.
      procedure Copy_Files (Source : Zip_Source) is
         Buffer : Stream_Element_Array (1 .. Copy_Bytes);
         Left   : Stream_Element_Offset := Source.Place;
         Count  : Stream_Element_Offset;
      begin
         Stream_IO.Set_Index (Source.File, 1);
         while Left > 0 loop
            if Archive_Work_Cancelled (Output_Path, Working) then
               Status := Zlib.Cancelled;
               return;
            end if;
            Count := Stream_Element_Offset'Min (Left, Buffer'Length);
            Read_Whole (Source.File, Buffer (1 .. Count));
            Stream_IO.Write (Output, Buffer (1 .. Count));
            Left := Left - Count;
         end loop;
      end Copy_Files;

      --  Copy the list of Source, its places moved by Shift.
      procedure Copy_List (Source : Zip_Source; Shift : Interfaces.Unsigned_32) is
         type List_Access is access Stream_Element_Array;
         for List_Access'Storage_Size use Integer (Source.Length) + 64;
         List : constant List_Access := new Stream_Element_Array (1 .. Source.Length);
      begin
         Stream_IO.Set_Index (Source.File, Stream_IO.Positive_Count (Source.Place + 1));
         Read_Whole (Source.File, List.all);
         if Moved (List.all, Source.Entries, Shift) then
            Stream_IO.Write (Output, List.all);
         else
            Status := Zlib.Unsupported_Method;
         end if;
      end Copy_List;

      procedure Close_All is
      begin
         Close (Old);
         Close (More);
         if Stream_IO.Is_Open (Output) then
            Stream_IO.Close (Output);
         end if;
      end Close_All;
   begin
      Open (Old, Archive, Old_Plain);
      Open (More, Added, More_Plain);
      if not Old_Plain or else not More_Plain
        or else Old.Entries + More.Entries > Most_Entries
        or else Old.Place + More.Place > Most_Bytes - Old.Length - More.Length
      then
         Close_All;
         Status := Zlib.Unsupported_Method;
         return;
      end if;
      Status := Zlib.Ok;
      Hostkit.Fs.Create_Stream (Output, Path => Output_Path);
      Copy_Files (Old);
      if Status = Zlib.Ok then
         Copy_Files (More);
      end if;
      if Status = Zlib.Ok then
         Copy_List (Old, Shift => 0);
      end if;
      if Status = Zlib.Ok then
         Copy_List (More, Shift => Interfaces.Unsigned_32 (Old.Place));
      end if;
      if Status = Zlib.Ok then
         declare
            Ending : Stream_Element_Array (1 .. End_Bytes) := [others => 0];
         begin
            Put_32 (Ending, 0, End_Mark);
            Put_16 (Ending, Disk_Count, Old.Entries + More.Entries);
            Put_16 (Ending, Entry_Count, Old.Entries + More.Entries);
            Put_32 (Ending, List_Bytes, Interfaces.Unsigned_32 (Old.Length + More.Length));
            Put_32 (Ending, List_Place, Interfaces.Unsigned_32 (Old.Place + More.Place));
            Put_16 (Ending, Comment_Length, Length (Old.Comment));
            Stream_IO.Write (Output, Ending);
            Stream_IO.Write
              (Output,
               [for I in 1 .. Stream_Element_Offset (Length (Old.Comment)) =>
                  Character'Pos (Element (Old.Comment, Positive (I)))]);
         end;
      end if;
      Close_All;
   exception
      when others =>
         Close_All;
         raise;
   end Join_Zips;

   ----------------------------------------------------------------------
   --  7z
   ----------------------------------------------------------------------

   --  Extract the 7z and write it anew with the new files after the old.
   procedure Write_Seven_Zip_Anew
     (Archive     : String;
      Input_Paths : Files.Types.String_Vectors.Vector;
      Entry_Names : Files.Types.String_Vectors.Vector;
      Output_Path : String;
      Scratch     : String;
      Status      : out Zlib.Status_Code)
   is
      Folder  : constant String := Hostkit.Fs.Join (Scratch, "held");
      Entries : constant Zlib.Archive_Entry_Array := Listed (Archive, Seven_Zip_Archive, Status);
      Paths, Names : Files.Types.String_Vectors.Vector;

      function Stop_Asked return Boolean is (Archive_Work_Cancelled (Output_Path, Working));
   begin
      if Status /= Zlib.Ok then
         return;
      elsif Files.Operations.Archives.Extraction.First_Unextractable_At (Entries, Scratch) /= "" then
         --  A name this folder cannot hold would not come back the same.
         Status := Zlib.Unsupported_Method;
         return;
      end if;
      Files.IO.Fs_Primitives.Create_Directory (Folder);
      Zlib.Extract_Archive_File_To_Directory (Archive, Folder, "", Cancel => Stop_Asked'Access, Status => Status);
      if Status /= Zlib.Ok then
         return;
      end if;
      for Item of Entries loop
         declare
            Path : constant String := Zlib.Entry_Path_Name (To_String (Item.Name));
            Name : constant String :=
              (if Path'Length > 1 and then Path (Path'Last) = '/' then Path (Path'First .. Path'Last - 1) else Path);
            Full : constant String := Hostkit.Fs.Join (Folder, Name);
         begin
            --  A link, or what was not extracted, would be lost.
            --  refusal-safe: one that is not seen leaves the archive as it is
            if Hostkit.Fs.Is_Link (Full) or else not Files.IO.Fs_Primitives.Entry_Exists (Full) then
               Status := Zlib.Unsupported_Method;
               return;
            end if;
            Paths.Append (To_Unbounded_String (Full));
            Names.Append (To_Unbounded_String (Name));
         end;
      end loop;
      Paths.Append (Input_Paths);
      Names.Append (Entry_Names);
      Files.Operations.Archives.Writing.Write (Seven_Zip_Archive, Paths, Names, Output_Path, Status);
   end Write_Seven_Zip_Anew;

   --  Whether the new archive lists as many entries as the old one and what
   --  was added come to: the old one is given up for it.
   function Holds_All
     (Archive, Output_Path : String; Format : Archive_Format; Added : Natural) return Boolean
   is
      Before, After : Zlib.Status_Code;
      Old_Count : constant Natural := Listed (Archive, Format, Before)'Length;
      New_Count : constant Natural := Listed (Output_Path, Format, After)'Length;
   begin
      return Before = Zlib.Ok and then After = Zlib.Ok and then New_Count = Old_Count + Added;
   end Holds_All;

   procedure Write
     (Archive     : String;
      Format      : Archive_Format;
      Input_Paths : Files.Types.String_Vectors.Vector;
      Entry_Names : Files.Types.String_Vectors.Vector;
      Output_Path : String;
      Scratch     : String;
      Status      : out Zlib.Status_Code) is
   begin
      case Format is
         when Zip_Archive =>
            declare
               Added : constant String := Hostkit.Fs.Join (Scratch, "added.zip");
            begin
               Files.Operations.Archives.Writing.Write (Zip_Archive, Input_Paths, Entry_Names, Added, Status);
               if Status = Zlib.Ok then
                  Join_Zips (Archive, Added, Output_Path, Status);
               end if;
            end;
         when Seven_Zip_Archive =>
            Write_Seven_Zip_Anew (Archive, Input_Paths, Entry_Names, Output_Path, Scratch, Status);
         when Tar_Format =>
            Files.Operations.Archives.Tars.Write
              (Format, Input_Paths, Entry_Names, Output_Path, Status, Before => Archive);
      end case;
      if Status = Zlib.Ok and then not Holds_All (Archive, Output_Path, Format, Natural (Input_Paths.Length)) then
         Status := Zlib.Unsupported_Method;
      end if;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, Trace_Name);
         Status := Zlib.Input_File_Error;
   end Write;

end Files.Operations.Archives.Adding;
