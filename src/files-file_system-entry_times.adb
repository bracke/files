with Ada.Calendar.Formatting;
with Ada.Strings.Unbounded;
with Files.File_Identities;
with Hostkit.Fs;
with Hostkit.Metadata;

package body Files.File_System.Entry_Times is

   use Ada.Strings.Unbounded;

   Refused : constant Mutation_Result :=
     (Success => False, Error_Key => To_Unbounded_String ("error.date.failed"));

   --  Value in seconds since 1970, UTC.
   function Seconds (Value : Ada.Calendar.Time) return Long_Long_Integer is
      use type Ada.Calendar.Time;
   begin
      return Long_Long_Integer (Value - Ada.Calendar.Formatting.Time_Of (1970, 1, 1, Time_Zone => 0));
   end Seconds;

   function Set_Modified
     (Path     : String;
      Modified : Ada.Calendar.Time;
      Before   : out Hostkit.Metadata_Copy.Entry_Times;
      After    : out Hostkit.Metadata_Copy.Entry_Times;
      Identity : out UString)
      return Mutation_Result is
   begin
      Before := [others => 0];
      After := [others => 0];
      Identity := Null_Unbounded_String;
      if Hostkit.Fs.Is_Link (Path)
        or else not Hostkit.Metadata_Copy.Capture_Times (Path, Before)
        or else not Hostkit.Metadata.Set_File_Times (Path, Seconds (Modified), Seconds (Modified))
        or else not Hostkit.Metadata_Copy.Capture_Times (Path, After)
      then
         return Refused;
      end if;
      --  Only the change moves: when it was read goes back.
      After (1 .. 2) := Before (1 .. 2);
      if not Hostkit.Metadata_Copy.Apply_Times (Path, After) then
         return Refused;
      end if;
      --  Asked only now: macOS moves the time an entry was made, which is part
      --  of its identity there, back to an earlier time of change.
      Identity := To_Unbounded_String (Files.File_Identities.Token (Path));
      return (Success => True, Error_Key => Null_Unbounded_String);
   end Set_Modified;

   function Put_Back
     (Path     : String;
      Expected : String;
      Times    : Hostkit.Metadata_Copy.Entry_Times)
      return Boolean is
     (Expected /= ""
      and then Files.File_Identities.Token (Path) = Expected
      and then Hostkit.Metadata_Copy.Apply_Times (Path, Times));

end Files.File_System.Entry_Times;
