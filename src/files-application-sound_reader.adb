with Ada.Strings.Unbounded;
with Audiolib.Descriptions;
with Audiolib.Readers;
with Files.Application.Background_Slots;
with Files.Application.Film_Subtitles;
with Videolib.Limits;
with Videolib.Metadata;
with Videolib.Readers;
with Videolib.Timestamps;

package body Files.Application.Sound_Reader is
   use Ada.Strings.Unbounded;
   use Files.Sound_Types;
   use type Audiolib.Frame_Count;
   use type Audiolib.Status_Code;

   --  What is asked: the file's revision, and whether it is a film.
   type Request_Of is record
      Stamp : Unbounded_String;
      Film  : Boolean := False;
   end record;

   --  What a film says: it opens only when its pictures can be decoded.
   function Read_Film (Path : String) return Sound_Info is
      use type Videolib.Status_Code;
      use type Videolib.Tick;
      Reader : Videolib.Readers.Reader;
      Status : Videolib.Status_Code;
   begin
      Videolib.Readers.Open_File
        (Reader, Path, Videolib.Readers.Default_Options, Videolib.Limits.Default_Limits, Status);
      if Status /= Videolib.Ok then
         return (others => <>);
      end if;
      declare
         About  : constant Videolib.Metadata.Media_Info := Videolib.Readers.Inspect (Reader);
         Length : constant Videolib.Timestamps.Timestamp := About.Duration;
      begin
         Videolib.Readers.Close (Reader);
         return
           (Playable => True,
            Length   =>
              (if not Length.Known or else Length.Value <= 0 then 0
               else Natural (Videolib.Tick'Min (Length.Value / 1_000_000, Videolib.Tick (Natural'Last)))),
            Subtitled => Film_Subtitles.Has_Any (Path, About.Tracks));
      end;
   end Read_Film;

   function Read (Path : String; Arguments : Request_Of) return Sound_Info is
      Reader : Audiolib.Readers.Reader;
      Status : Audiolib.Status_Code;
   begin
      if Arguments.Film then
         return Read_Film (Path);
      end if;
      Audiolib.Readers.Open_File (Reader, Path, Status);
      if Status /= Audiolib.Ok then
         return (others => <>);
      end if;
      declare
         About : constant Audiolib.Descriptions.Description := Audiolib.Readers.Description (Reader);
         Rate  : constant Natural := About.Sample_Rate;
      begin
         Audiolib.Readers.Close (Reader);
         if Rate = 0 or else About.Channels = 0 then
            return (others => <>);
         end if;
         return
           (Playable => True,
            Length   =>
              (if not About.Total_Known then 0
               else Natural
                 (Audiolib.Frame_Count'Min
                    (About.Total_Frames / Audiolib.Frame_Count (Rate),
                     Audiolib.Frame_Count (Natural'Last / 1_000 - 1)) * 1_000
                  + (About.Total_Frames mod Audiolib.Frame_Count (Rate)) * 1_000 / Audiolib.Frame_Count (Rate))),
            Subtitled => False);
      end;
   end Read;

   function Nothing return Sound_Info is ((others => <>));

   --  The model keeps every answer.
   function Always (Info : Sound_Info) return Boolean is
      pragma Unreferenced (Info);
   begin
      return True;
   end Always;

   package Slots is new Files.Application.Background_Slots
     (Parameters  => Request_Of,
      Result      => Sound_Info,
      Work        => Read,
      Failed      => Nothing,
      Handed_Once => Always);

   procedure Poll
     (Owner : Window_Key;
      Path  : String;
      Film  : Boolean;
      Stamp : String;
      Info  : out Sound_Info;
      Ready : out Boolean)
   is
      Asked : Boolean;
   begin
      Slots.Take (Owner, Path, (To_Unbounded_String (Stamp), Film), Info, Ready, Asked);
      if not Asked then
         Slots.Request (Owner, Path, (To_Unbounded_String (Stamp), Film));
      end if;
   end Poll;

   procedure Release (Owner : Window_Key) is
   begin
      Slots.Release (Owner);
   end Release;

end Files.Application.Sound_Reader;
