with Ada.Directories;
with Ada.Streams.Stream_IO;
with Ada.Strings.Unbounded;
with Ada.Unchecked_Deallocation;
with Audiolib.Container_Tags;
with Audiolib.Descriptions;
with Audiolib.Diagnostics;
with Audiolib.Flac_Tags;
with Audiolib.ID3_Tags;
with Audiolib.Ogg_Tags;
with Audiolib.Readers;
with Audiolib.Wav_Tags;
with Files.Diagnostics;
with Files.Text_Case;
with Hostkit.Fs;

package body Files.File_System.Sound_Tags is
   use Ada.Strings.Unbounded;
   use Files.Media_Facts;
   use type Audiolib.Status_Code;

   Trace_Name : constant String := "Files.File_System.Sound_Tags";
   Failed_Key : constant String := "error.tags.failed";

   --  The largest file whose details are changed: it is held whole.
   Max_Bytes : constant := 128 * 1024 * 1024;

   type Text_Access is access String;
   procedure Free is new Ada.Unchecked_Deallocation (String, Text_Access);

   --  Which field a tag is, by the name its format gives it; Found is False
   --  for any other.
   procedure Name_Field (Name : String; Field : out Sound_Field; Found : out Boolean) is
   begin
      Found := True;
      Field := Title;
      if Name in "title" | "tit2" | "inam" then
         Field := Title;
      elsif Name in "artist" | "tpe1" | "iart" then
         Field := Artist;
      elsif Name in "album" | "talb" | "iprd" then
         Field := Album;
      elsif Name in "genre" | "tcon" | "ignr" then
         Field := Genre;
      elsif Name in "date" | "year" | "tdrc" | "tyer" | "icrd" then
         Field := Year;
      elsif Name in "comment" | "comm" | "description" | "icmt" then
         Field := Comment;
      else
         Found := False;
      end if;
   end Name_Field;

   --  As Read, with the kind of file it is.
   function Read_From
     (Path      : String;
      Values    : out Sound_Details;
      Container : out Audiolib.Container_Kind) return Boolean
   is
      use type Audiolib.Codec_Id;
      Reader : Audiolib.Readers.Reader;
      Status : Audiolib.Status_Code;
   begin
      Values := [others => Null_Unbounded_String];
      Container := Audiolib.Unknown_Container;
      Audiolib.Readers.Open_File (Reader, Path, Status);
      if Status /= Audiolib.Ok then
         return False;
      end if;
      declare
         About : constant Audiolib.Descriptions.Description := Audiolib.Readers.Description (Reader);
      begin
         Audiolib.Readers.Close (Reader);
         for Tag of About.Tags loop
            declare
               Field : Sound_Field;
               Found : Boolean;
            begin
               Name_Field (Files.Text_Case.To_Lower_Ascii (Audiolib.Descriptions.Name (Tag)), Field, Found);
               if Found and then Length (Values (Field)) = 0 then
                  Values (Field) := To_Unbounded_String (Audiolib.Descriptions.Value (Tag));
               end if;
            end;
         end loop;
         Container := About.Container;
         --  The kinds of file whose details audiolib writes.
         return
           (case Container is
               when Audiolib.WAV | Audiolib.FLAC_Stream | Audiolib.MP3_Stream | Audiolib.ADTS | Audiolib.MP4_File =>
                  True,
               when Audiolib.CAF => About.Codec = Audiolib.ALAC,
               when Audiolib.Ogg => About.Codec in Audiolib.Opus | Audiolib.Vorbis,
               when others       => False);
      end;
   exception
      when Error : others =>
         Files.Diagnostics.Note (Error, Trace_Name);
         return False;
   end Read_From;

   function Read (Path : String; Values : out Sound_Details) return Boolean is
      Container : Audiolib.Container_Kind;
   begin
      return Read_From (Path, Values, Container);
   end Read;

   function Write_Changed
     (Path   : String;
      Staged : String;
      Field  : Sound_Field;
      Value  : String) return Mutation_Result
   is
      package Stream_IO renames Ada.Streams.Stream_IO;
      use type Ada.Directories.File_Size;

      Values    : Sound_Details;
      Container : Audiolib.Container_Kind;
      Data      : Text_Access;
      File      : Stream_IO.File_Type;
      --  The file made: Before, Size bytes of Data past the first Skip, and After.
      Before, After : Unbounded_String;
      Skip, Size    : Natural := 0;
      Status        : Audiolib.Status_Code;
      Notes         : Audiolib.Diagnostics.Diagnostic_List;
      Key           : constant Audiolib.Flac_Tags.Field :=
        (case Field is
            when Title   => Audiolib.Flac_Tags.Title,
            when Artist  => Audiolib.Flac_Tags.Artist,
            when Album   => Audiolib.Flac_Tags.Album,
            when Genre   => Audiolib.Flac_Tags.Genre,
            when Year    => Audiolib.Flac_Tags.Date,
            when Comment => Audiolib.Flac_Tags.Comment);

      function Refused (Reason : String) return Mutation_Result is
      begin
         Free (Data);
         return (Success => False, Error_Key => To_Unbounded_String (Reason));
      end Refused;

      --  A piece at a time: as one string it might not fit the stack.
      procedure Put (Text : Unbounded_String) is
         Piece : constant := 65_536;
         From  : Positive := 1;
      begin
         while From <= Length (Text) loop
            String'Write
              (Stream_IO.Stream (File), Slice (Text, From, Natural'Min (Length (Text), From + Piece - 1)));
            From := From + Piece;
         end loop;
      end Put;
   begin
      if not Read_From (Path, Values, Container) then
         return Refused ("error.tags.unsupported");
      elsif Hostkit.Fs.Size_Of (Path) > Max_Bytes then
         return Refused ("error.tags.too_large");
      end if;
      Data := new String (1 .. Natural (Hostkit.Fs.Size_Of (Path)));
      Hostkit.Fs.Open_Stream (File, Stream_IO.In_File, Path);
      String'Read (Stream_IO.Stream (File), Data.all);
      Stream_IO.Close (File);

      case Container is
         when Audiolib.WAV =>
            Audiolib.Wav_Tags.Rewrite (Data.all, Key, Value, Before, After, Skip, Size, Status, Notes);
         when Audiolib.CAF | Audiolib.MP4_File =>
            Audiolib.Container_Tags.Rewrite (Data.all, Key, Value, Before, After, Skip, Size, Status, Notes);
         when Audiolib.Ogg =>
            Audiolib.Ogg_Tags.Rewrite (Data.all, Key, Value, Before, Skip, Status, Notes);
            Size := Data'Length - Skip;
         when Audiolib.FLAC_Stream =>
            Audiolib.Flac_Tags.Rewrite
              (Data (1 .. Natural'Min (Data'Length, Audiolib.Flac_Tags.Limit)), Key, Value, Before, Skip, Status,
               Notes);
            Size := Data'Length - Skip;
         when others =>
            Audiolib.ID3_Tags.Rewrite (Data.all, Key, Value, Before, Skip, Status, Notes);
            Size := Data'Length - Skip;
      end case;
      if Status /= Audiolib.Ok or else Skip > Data'Length - Size then
         Files.Diagnostics.Trace (Trace_Name, "rewrite_status=" & Status'Image);
         return Refused ("error.tags.unsupported");
      end if;

      Hostkit.Fs.Create_Stream (File, Path => Staged);
      Put (Before);
      String'Write (Stream_IO.Stream (File), Data (Skip + 1 .. Skip + Size));
      Put (After);
      Stream_IO.Close (File);
      --  What was written is read before it may take the song's place.
      if not Read (Staged, Values) or else To_String (Values (Field)) /= Value then
         return Refused (Failed_Key);
      end if;
      Free (Data);
      return (Success => True, others => <>);
   exception
      when Error : others =>
         Files.Diagnostics.Note (Error, Trace_Name);
         if Stream_IO.Is_Open (File) then
            Stream_IO.Close (File);
         end if;
         return Refused (Failed_Key);
   end Write_Changed;

end Files.File_System.Sound_Tags;
