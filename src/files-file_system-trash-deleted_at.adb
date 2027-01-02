with Ada.Strings.Fixed;

separate (Files.File_System.Trash)
function Deleted_At (Info_Path : String; When_It_Was : out Ada.Calendar.Time) return Boolean is
   Most    : constant := 1_024 * 1_024;
   Key     : constant String := ASCII.LF & "DeletionDate=";
   Stamp   : constant String := "YYYY-MM-DDThh:mm:ss";
   Read_It : Boolean;
begin
   When_It_Was := Ada.Calendar.Clock;
   if Hostkit.Fs.Is_Link (Info_Path)
     --  refusal-safe: one not seen says no date, and its item stays.
     or else not Files.IO.Fs_Primitives.Exists (Info_Path)
     or else Files.IO.Fs_Primitives.Kind (Info_Path) /= Ada.Directories.Ordinary_File
   then
      return False;
   end if;
   declare
      Text  : constant String := Read_Preview_Text (Info_Path, Most, Read_It);
      Found : constant Natural := Ada.Strings.Fixed.Index (Text, Key);
      First : constant Positive := Found + Key'Length;

      --  A number written in digits alone; -1 for anything else.
      function Number (From, Length : Positive) return Integer is
         Result : Natural := 0;
      begin
         for Letter of Text (First + From - 1 .. First + From + Length - 2) loop
            if Letter not in '0' .. '9' then
               return -1;
            end if;
            Result := Result * 10 + Character'Pos (Letter) - Character'Pos ('0');
         end loop;
         return Result;
      end Number;
   begin
      if not Read_It or else Found = 0 or else Text'Last < First + Stamp'Length - 1 then
         return False;
      end if;
      for Index in Stamp'Range loop
         if Stamp (Index) in '-' | 'T' | ':' and then Text (First + Index - 1) /= Stamp (Index) then
            return False;
         end if;
      end loop;
      --  Local time, as the specification has it; what is no date raises.
      When_It_Was := Ada.Calendar.Time_Of
        (Ada.Calendar.Year_Number (Number (1, 4)), Ada.Calendar.Month_Number (Number (6, 2)),
         Ada.Calendar.Day_Number (Number (9, 2)),
         Ada.Calendar.Day_Duration (Number (12, 2) * 3_600 + Number (15, 2) * 60 + Number (18, 2)));
      return True;
   end;
exception
   when Swallowed : others =>
      Files.Diagnostics.Note (Swallowed, "Files.File_System");
      return False;
end Deleted_At;
