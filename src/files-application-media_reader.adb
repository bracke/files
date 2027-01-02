with Files.Text_Case;
with Ada.Real_Time;
with Ada.Strings.Unbounded;
with Audiolib.Descriptions;
with Audiolib.Readers;
with Files.Application.Background_Slots;
with Files.Diagnostics;
with Files.Images.Photo_Details;
with Videolib.Limits;
with Videolib.Readers;
with Videolib.Timestamps;
with Videolib.Tracks;

package body Files.Application.Media_Reader is
   use Ada.Strings.Unbounded;
   use Files.Media_Facts;

   --  How long one batch may take before what it has is handed out.
   Batch_Time : constant Ada.Real_Time.Time_Span := Ada.Real_Time.Milliseconds (250);

   --  How long a sound is and its artist. A file whose container tells
   --  nothing keeps its facts empty.
   function Sound_Facts (Path : String) return Facts is
      use type Audiolib.Frame_Count;
      use type Audiolib.Status_Code;
      Reader : Audiolib.Readers.Reader;
      Status : Audiolib.Status_Code;
      Result : Facts;
   begin
      Audiolib.Readers.Open_File (Reader, Path, Status);
      if Status /= Audiolib.Ok then
         return Result;
      end if;
      declare
         About : constant Audiolib.Descriptions.Description := Audiolib.Readers.Description (Reader);
         Rate  : constant Audiolib.Frame_Count := Audiolib.Frame_Count (About.Sample_Rate);
      begin
         Audiolib.Readers.Close (Reader);
         if About.Total_Known and then Rate > 0 then
            Result.Milliseconds :=
              Natural (Audiolib.Frame_Count'Min
                         (About.Total_Frames / Rate, Audiolib.Frame_Count (Natural'Last / 1_000 - 1))
                       * 1_000
                       + (About.Total_Frames mod Rate) * 1_000 / Rate);
         end if;
         for Tag of About.Tags loop
            --  ID3 names it by its frame.
            if Files.Text_Case.To_Lower_Ascii (Audiolib.Descriptions.Name (Tag)) in "artist" | "tpe1"
              and then Length (Result.Artist) = 0
            then
               Result.Artist := To_Unbounded_String (Audiolib.Descriptions.Value (Tag));
            end if;
         end loop;
      end;
      return Result;
   end Sound_Facts;

   --  How long a film is and the size its first picture track is shown at.
   function Film_Facts (Path : String) return Facts is
      use type Videolib.Status_Code;
      use type Videolib.Tick;
      use type Videolib.Tracks.Track_Kind;
      Reader : Videolib.Readers.Reader;
      Status : Videolib.Status_Code;
      Result : Facts;
   begin
      Videolib.Readers.Open_File
        (Reader, Path, Videolib.Readers.Default_Options, Videolib.Limits.Default_Limits, Status);
      if Status /= Videolib.Ok then
         return Result;
      end if;
      declare
         Length : constant Videolib.Timestamps.Timestamp := Videolib.Readers.Inspect (Reader).Duration;
      begin
         if Length.Known and then Length.Value > 0 then
            Result.Milliseconds :=
              Natural (Videolib.Tick'Min (Length.Value / 1_000_000, Videolib.Tick (Natural'Last)));
         end if;
         for Track of Videolib.Readers.Inspect (Reader).Tracks loop
            if Track.Kind = Videolib.Tracks.Video_Track and then Result.Width = 0 then
               Result.Width := Track.Video.Display_Width;
               Result.Height := Track.Video.Display_Height;
               if Result.Width = 0 or else Result.Height = 0 then
                  Result.Width := Track.Video.Coded_Width;
                  Result.Height := Track.Video.Coded_Height;
               end if;
            end if;
         end loop;
      end;
      Videolib.Readers.Close (Reader);
      return Result;
   end Film_Facts;

   --  What one file says; a file whose reader raises says nothing.
   function Facts_Of (Path, Filetype : String) return Facts is
      Family : constant String := Filetype (Filetype'First .. Filetype'First + 5);
      Result : Facts;
   begin
      if Family = "audio/" then
         return Sound_Facts (Path);
      elsif Family = "video/" then
         return Film_Facts (Path);
      end if;
      Files.Images.File_Extent (Path, Result.Width, Result.Height);
      Result.Taken := Files.Images.Photo_Details.Read (Path).Taken;
      return Result;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Application.Media_Reader");
         return (others => <>);
   end Facts_Of;

   --  The files of one batch; the slot's path is the first's.
   function Read (Path : String; Wanted : Target_Vectors.Vector) return Answer_Vectors.Vector is
      pragma Unreferenced (Path);
      use type Ada.Real_Time.Time;
      Until_Time : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Batch_Time;
   begin
      return Result : Answer_Vectors.Vector do
         for File of Wanted loop
            Result.Append
              (Answer'
                 (Path   => File.Path,
                  Listed => File.Listed,
                  Found  =>
                    (if Is_Media (To_String (File.Filetype))
                     then Facts_Of (To_String (File.Path), To_String (File.Filetype))
                     else (others => <>))));
            exit when Ada.Real_Time.Clock >= Until_Time;
         end loop;
      end return;
   end Read;

   function Nothing return Answer_Vectors.Vector is (Answer_Vectors.Empty_Vector);

   function Always (Value : Answer_Vectors.Vector) return Boolean is
      pragma Unreferenced (Value);
   begin
      return True;
   end Always;

   package Slots is new Files.Application.Background_Slots
     (Parameters  => Target_Vectors.Vector,
      Result      => Answer_Vectors.Vector,
      Work        => Read,
      Failed      => Nothing,
      Handed_Once => Always,
      "="         => Target_Vectors."=");

   procedure Poll
     (Owner  : Window_Key;
      Wanted : Target_Vectors.Vector;
      Found  : out Answer_Vectors.Vector;
      Ready  : out Boolean)
   is
      First : constant String := To_String (Wanted.First_Element.Path);
      Asked : Boolean;
   begin
      Slots.Take (Owner, First, Wanted, Found, Ready, Asked);
      if not Asked then
         Slots.Request (Owner, First, Wanted);
      end if;
   end Poll;

   procedure Release (Owner : Window_Key) is
   begin
      Slots.Release (Owner);
   end Release;

end Files.Application.Media_Reader;
