with Ada.Strings.Unbounded;
with Audiolib.Descriptions;
with Audiolib.Readers;
with Files.Application.Background_Slots;

package body Files.Application.Sound_Reader is
   use Ada.Strings.Unbounded;
   use Files.Sound_Types;
   use type Audiolib.Frame_Count;
   use type Audiolib.Status_Code;

   function Read (Path : String; Stamp : Unbounded_String) return Sound_Info is
      pragma Unreferenced (Stamp);
      Reader : Audiolib.Readers.Reader;
      Status : Audiolib.Status_Code;
   begin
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
                  + (About.Total_Frames mod Audiolib.Frame_Count (Rate)) * 1_000 / Audiolib.Frame_Count (Rate))));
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
     (Parameters  => Unbounded_String,
      Result      => Sound_Info,
      Work        => Read,
      Failed      => Nothing,
      Handed_Once => Always);

   procedure Poll
     (Owner : Window_Key;
      Path  : String;
      Stamp : String;
      Info  : out Sound_Info;
      Ready : out Boolean)
   is
      Asked : Boolean;
   begin
      Slots.Take (Owner, Path, To_Unbounded_String (Stamp), Info, Ready, Asked);
      if not Asked then
         Slots.Request (Owner, Path, To_Unbounded_String (Stamp));
      end if;
   end Poll;

   procedure Release (Owner : Window_Key) is
   begin
      Slots.Release (Owner);
   end Release;

end Files.Application.Sound_Reader;
