with Ada.Calendar.Formatting;

with GNAT.OS_Lib;

with Files.Diagnostics;
with Files.IO.Fs_Primitives;
with Files.Types;

package body Files.Images.Taken_Dates is

   use Ada.Streams;

   --  A camera writes its details before the picture.
   Most_Read : constant := 256 * 1_024;

   function Taken_In (Data : Stream_Element_Array) return Ada.Calendar.Time is

      --  The details' own numbering starts at Base.
      function Date_At (Base : Stream_Element_Offset) return Ada.Calendar.Time is
         Big  : constant Boolean := Data (Base) = Character'Pos ('M');

         --  An unsigned number of Count bytes at Place, counted from Base;
         --  0 past the end of what was read.
         function Number (Place : Long_Long_Integer; Count : Positive) return Long_Long_Integer is
            Result : Long_Long_Integer := 0;
         begin
            if Place < 0 or else Place > Long_Long_Integer (Data'Last - Base) - Long_Long_Integer (Count) + 1 then
               return 0;
            end if;
            for Step in 0 .. Count - 1 loop
               Result :=
                 Result * 256
                 + Long_Long_Integer
                     (Data (Base + Stream_Element_Offset (Place)
                            + Stream_Element_Offset (if Big then Step else Count - 1 - Step)));
            end loop;
            return Result;
         end Number;

         --  The value of a directory's entry Tag; 0 when it has none.
         function Value_Of (Directory : Long_Long_Integer; Tag : Long_Long_Integer) return Long_Long_Integer is
         begin
            if Directory > 0 then
               for Index in 0 .. Number (Directory, 2) - 1 loop
                  if Number (Directory + 2 + 12 * Index, 2) = Tag then
                     return Number (Directory + 2 + 12 * Index + 8, 4);
                  end if;
               end loop;
            end if;
            return 0;
         end Value_Of;

         --  "2026:12:24 18:30:05", written at Place.
         function Date_Text (Place : Long_Long_Integer) return String is
            Result : String (1 .. 19) := [others => ' '];
         begin
            if Place > 0 then
               for Index in Result'Range loop
                  Result (Index) := Character'Val (Number (Place + Long_Long_Integer (Index) - 1, 1));
               end loop;
            end if;
            return Result;
         end Date_Text;

         First   : constant Long_Long_Integer := Number (4, 4);
         --  When it was taken, and when it was made digital; the file's own
         --  date, which a later program may have set, is no answer.
         Details : constant Long_Long_Integer := Value_Of (First, 16#8769#);
         Text    : constant String := Date_Text (Value_Of (Details, 16#9003#));
         Second  : constant String := Date_Text (Value_Of (Details, 16#9004#));
         Found   : constant String := (if Text (5) = ':' then Text else Second);
      begin
         if Number (2, 2) /= 42 or else Found (5) /= ':' then
            return Files.Types.Unknown_Time;
         end if;
         --  The camera's clock says no zone: shown as it was written.
         return
           Ada.Calendar.Time_Of
             (Ada.Calendar.Year_Number'Value (Found (1 .. 4)),
              Ada.Calendar.Month_Number'Value (Found (6 .. 7)),
              Ada.Calendar.Day_Number'Value (Found (9 .. 10)),
              Ada.Calendar.Formatting.Seconds_Of
                (Ada.Calendar.Formatting.Hour_Number'Value (Found (12 .. 13)),
                 Ada.Calendar.Formatting.Minute_Number'Value (Found (15 .. 16)),
                 Ada.Calendar.Formatting.Second_Number'Value (Found (18 .. 19))));
      exception
         when Constraint_Error | Ada.Calendar.Time_Error =>
            --  No date: "0000:00:00 00:00:00" is what a camera without one writes.
            return Files.Types.Unknown_Time;
      end Date_At;

      function Opens_Block (Place : Stream_Element_Offset) return Boolean is
        (Place + 3 <= Data'Last
         and then
           (Data (Place .. Place + 3) = [Character'Pos ('I'), Character'Pos ('I'), 42, 0]
            or else Data (Place .. Place + 3) = [Character'Pos ('M'), Character'Pos ('M'), 0, 42]));
   begin
      if Data'Length = 0 then
         return Files.Types.Unknown_Time;
      elsif Opens_Block (Data'First) then
         return Date_At (Data'First);
      end if;
      --  JPEG and HEIC name the block "Exif" and two zeros, PNG "eXIf".
      for Place in Data'First .. Data'Last - 9 loop
         if Data (Place) in Character'Pos ('E') | Character'Pos ('e')
           and then Data (Place + 3) = Character'Pos ('f')
           and then Data (Place + 1) in Character'Pos ('x') | Character'Pos ('X')
         then
            if Opens_Block (Place + 6) then
               return Date_At (Place + 6);
            elsif Opens_Block (Place + 4) then
               return Date_At (Place + 4);
            end if;
         end if;
      end loop;
      return Files.Types.Unknown_Time;
   end Taken_In;

   function Taken_At (Path : String) return Ada.Calendar.Time is
      use type GNAT.OS_Lib.File_Descriptor;
      File   : GNAT.OS_Lib.File_Descriptor := Files.IO.Fs_Primitives.Open_Regular_Read (Path);
      Data   : Stream_Element_Array (1 .. Most_Read);
      Filled : Natural := 0;
      Count  : Integer;
   begin
      if File = GNAT.OS_Lib.Invalid_FD then
         return Files.Types.Unknown_Time;
      end if;
      while Filled < Most_Read loop
         Count :=
           GNAT.OS_Lib.Read (File, Data (Stream_Element_Offset (Filled) + 1)'Address, Most_Read - Filled);
         exit when Count <= 0;
         Filled := Filled + Count;
      end loop;
      GNAT.OS_Lib.Close (File);
      File := GNAT.OS_Lib.Invalid_FD;
      return Taken_In (Data (1 .. Stream_Element_Offset (Filled)));
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Images.Taken_Dates");
         if File /= GNAT.OS_Lib.Invalid_FD then
            GNAT.OS_Lib.Close (File);
         end if;
         return Files.Types.Unknown_Time;
   end Taken_At;

end Files.Images.Taken_Dates;
