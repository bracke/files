with Ada.Characters.Handling;
with Ada.Directories;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Streams.Stream_IO;
with Files.Diagnostics;
with Files.IO.Fs_Primitives;
with Files.Localization;
with Files.Name_Parts;
with Files.Text_Encoding;
with Hostkit.Fs;
with Videolib.Limits;
with Videolib.Readers;
with Videolib.Subtitles;
with Videolib.Subtitles.Scripts;

package body Files.Application.Film_Subtitles is
   use Ada.Strings.Unbounded;
   use type Ada.Directories.File_Kind;
   use type Videolib.Status_Code;
   use type Videolib.Tracks.Track_Kind;

   --  The kinds of file read, the one that is found first counting.
   type File_Kind is (SRT, ASS, SSA, VTT);

   --  The largest that is read.
   Max_Bytes : constant := 16 * 1_024 * 1_024;

   --  The language the user reads: "de".
   function Own_Language return String is
      Tag : constant String :=
        Files.Localization.System_Locale;
   begin
      for Index in Tag'Range loop
         if Tag (Index) in '-' | '_' | '.' then
            return Ada.Characters.Handling.To_Lower (Tag (Tag'First .. Index - 1));
         end if;
      end loop;
      return Ada.Characters.Handling.To_Lower (Tag);
   end Own_Language;

   --  The file beside Path that holds its subtitles; "" for none.
   function Beside (Path : String; Kind : out File_Kind) return String is
      Base : constant String :=
        Hostkit.Fs.Join
          (Files.IO.Fs_Primitives.Parent_Directory (Path),
           Files.Name_Parts.Name_Stem (Files.Name_Parts.Leaf_Of (Path), False));

      function Is_There (Name : String) return Boolean is
        (Ada.Directories.Exists (Name) and then Ada.Directories.Kind (Name) = Ada.Directories.Ordinary_File
         and then Ada.Directories.Size (Name) in 1 .. Max_Bytes);

      function Named (Middle : String) return String is
      begin
         for Each in File_Kind loop
            declare
               Name : constant String := Base & Middle & "." & Ada.Characters.Handling.To_Lower (Each'Image);
            begin
               if Is_There (Name) then
                  Kind := Each;
                  return Name;
               end if;
            end;
         end loop;
         return "";
      end Named;

      Own : constant String := Named ("." & Own_Language);
   begin
      Kind := SRT;
      if Own /= "" then
         --  Kind again: it is the one of the file named.
         return Named ("." & Own_Language);
      end if;
      declare
         Plain : constant String := Named ("");
      begin
         return (if Plain /= "" then Plain else Named (".en"));
      end;
   exception
      when Failure : others =>
         Files.Diagnostics.Note (Failure, "Files.Application.Film_Subtitles.Beside");
         return "";
   end Beside;

   function Has_Any (Path : String; Tracks : Videolib.Tracks.Track_Vectors.Vector) return Boolean is
      Unused : File_Kind;
   begin
      return (for some Track of Tracks => Track.Kind = Videolib.Tracks.Subtitle_Track)
        or else Beside (Path, Unused) /= "";
   end Has_Any;

   function Whole_File (Name : String) return String is
      package Stream_IO renames Ada.Streams.Stream_IO;
      File   : Stream_IO.File_Type;
      Result : Unbounded_String;
   begin
      Hostkit.Fs.Open_Stream (File, Stream_IO.In_File, Name);
      declare
         Left  : Natural := Natural'Min (Natural (Stream_IO.Size (File)), Max_Bytes);
         Piece : String (1 .. 32 * 1_024);
      begin
         while Left > 0 loop
            declare
               Taken : constant Positive := Positive'Min (Left, Piece'Length);
            begin
               String'Read (Stream_IO.Stream (File), Piece (1 .. Taken));
               Append (Result, Piece (1 .. Taken));
               Left := Left - Taken;
            end;
         end loop;
      end;
      Stream_IO.Close (File);
      return To_String (Result);
   exception
      when others =>
         if Stream_IO.Is_Open (File) then
            Stream_IO.Close (File);
         end if;
         raise;
   end Whole_File;

   --  Read the file Name as subtitles. An old one is in Windows-1252, which
   --  videolib does not read.
   procedure Load
     (Name   : String;
      Kind   : File_Kind;
      Script : out Videolib.Subtitles.Scripts.Script;
      Status : out Videolib.Status_Code)
   is
      Text : constant String :=
        Files.Text_Encoding.Searchable_Text (Whole_File (Name), Complete => True);
      Data : Videolib.Byte_Array (1 .. Text'Length)
        with Import, Address => Text'Address;
      Cues : Videolib.Subtitles.Cue_Track;
   begin
      Script := Videolib.Subtitles.Scripts.Empty;
      case Kind is
         when ASS | SSA =>
            Videolib.Subtitles.Scripts.Parse (Data, Videolib.Subtitles.Scripts.ASS, Script, Status);
         when SRT | VTT =>
            declare
               Format : constant Videolib.Subtitles.Text_Format :=
                 (if Kind = SRT then Videolib.Subtitles.SRT else Videolib.Subtitles.WebVTT);
            begin
               Videolib.Subtitles.Parse
                 (Data, Format, Cues, Status,
                  Options => (Markup => Videolib.Subtitles.Keep_Markup, Errors => Videolib.Subtitles.Skip_Cue));
               if Status = Videolib.Ok then
                  Script := Videolib.Subtitles.Scripts.From_Cues (Cues, Format);
               end if;
            end;
      end case;
   end Load;

   --  The language a track says it is in, as Own_Language writes it: films
   --  name them by three letters (ISO 639-2) as often as by two.
   function Short_Language (Tag : String) return String is
      Low    : constant String := Ada.Characters.Handling.To_Lower (Tag);
      --  "ger" and then "de".
      Pairs  : constant String :=
        "deu de ger de eng en fra fr fre fr spa es ita it por pt nld nl dut nl dan da swe sv nor nb nob nb fin fi "
        & "pol pl rus ru ces cs cze cs tur tr ell el gre el hun hu ukr uk jpn ja kor ko zho zh chi zh ara ar heb he ";
      Found  : Natural;
   begin
      if Low'Length = 3 then
         Found := Ada.Strings.Fixed.Index (" " & Pairs, " " & Low & " ");
         if Found > 0 then
            return Pairs (Found + 4 .. Found + 5);
         end if;
      end if;
      for Index in Low'Range loop
         if Low (Index) in '-' | '_' then
            return Low (Low'First .. Index - 1);
         end if;
      end loop;
      return Low;
   end Short_Language;

   --  The film's own track to show: in the user's language, else the one it
   --  marks, else its first.
   function Own_Track (Path : String) return Videolib.Track_Id is
      Reader : Videolib.Readers.Reader;
      Status : Videolib.Status_Code;
      Result : Videolib.Track_Id := Videolib.No_Track;
      Marked : Boolean := False;
   begin
      Videolib.Readers.Open_File
        (Reader, Path, Videolib.Readers.Default_Options, Videolib.Limits.Default_Limits, Status);
      if Status /= Videolib.Ok then
         return Result;
      end if;
      for Track of Videolib.Readers.Inspect (Reader).Tracks loop
         if Track.Kind = Videolib.Tracks.Subtitle_Track then
            if Short_Language (To_String (Track.Language)) = Own_Language and then not Track.Forced then
               Result := Track.Id;
               exit;
            elsif Videolib."=" (Result, Videolib.No_Track) or else (Track.Default and then not Marked) then
               Result := Track.Id;
               Marked := Track.Default;
            end if;
         end if;
      end loop;
      Videolib.Readers.Close (Reader);
      return Result;
   end Own_Track;

   procedure Show (Film : in out Videolib.Players.Player; Path : String) is
      Kind   : File_Kind;
      Name   : constant String := Beside (Path, Kind);
      Script : Videolib.Subtitles.Scripts.Script;
      Status : Videolib.Status_Code := Videolib.Malformed;
   begin
      if Name /= "" then
         Load (Name, Kind, Script, Status);
      end if;
      if Status = Videolib.Ok then
         Videolib.Players.Show_Subtitles (Film, Script);
      else
         declare
            Track : constant Videolib.Track_Id := Own_Track (Path);
         begin
            if not Videolib."=" (Track, Videolib.No_Track) then
               Videolib.Players.Show_Subtitles (Film, Track, Status);
            end if;
         end;
      end if;
   exception
      when Failure : others =>
         Files.Diagnostics.Note (Failure, "Files.Application.Film_Subtitles");
   end Show;

end Files.Application.Film_Subtitles;
