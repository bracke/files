with Ada.Calendar.Formatting;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Unchecked_Deallocation;

with GNAT.OS_Lib;

with Files.Diagnostics;
with Files.IO.Fs_Primitives;

package body Files.Images.Photo_Details is

   use Ada.Streams;
   use Ada.Strings.Unbounded;

   --  A camera writes its details before the picture.
   Most_Read : constant := 256 * 1_024;

   --  The longest name of a camera or a lens that is shown.
   Most_Name : constant := 80;

   type Data_Access is access Stream_Element_Array;
   procedure Free is new Ada.Unchecked_Deallocation (Stream_Element_Array, Data_Access);

   function Details_In (Data : Stream_Element_Array) return Details is

      --  The block's own numbering starts at Base.
      function Block_At (Base : Stream_Element_Offset) return Details is
         Big : constant Boolean := Data (Base) = Character'Pos ('M');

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

         --  Where a directory's entry Tag is; 0 when it has none.
         function Entry_Of (Directory, Tag : Long_Long_Integer) return Long_Long_Integer is
         begin
            if Directory > 0 then
               for Index in 0 .. Number (Directory, 2) - 1 loop
                  if Number (Directory + 2 + 12 * Index, 2) = Tag then
                     return Directory + 2 + 12 * Index;
                  end if;
               end loop;
            end if;
            return 0;
         end Entry_Of;

         --  The value of a directory's entry Tag as a number: a short one or
         --  a long one, which for what is larger says where it is. 0 when
         --  there is none.
         function Value_Of (Directory, Tag : Long_Long_Integer) return Long_Long_Integer is
            Place : constant Long_Long_Integer := Entry_Of (Directory, Tag);
            Short : constant := 3;
         begin
            return
              (if Place = 0 then 0
               elsif Number (Place + 2, 2) = Short then Number (Place + 8, 2)
               else Number (Place + 8, 4));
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

         --  A directory's name Tag, in the characters there are in ASCII.
         function Name_Of (Directory, Tag : Long_Long_Integer) return String is
            Place  : constant Long_Long_Integer := Entry_Of (Directory, Tag);
            Count  : constant Long_Long_Integer := (if Place = 0 then 0 else Number (Place + 4, 4));
            --  Up to four characters are in the entry itself.
            From   : constant Long_Long_Integer := (if Count <= 4 then Place + 8 else Number (Place + 8, 4));
            Result : Unbounded_String;
         begin
            for Step in 0 .. Long_Long_Integer'Min (Count, Most_Name) - 1 loop
               declare
                  Code : constant Long_Long_Integer := Number (From + Step, 1);
               begin
                  exit when Code = 0;
                  if Code in 32 .. 126 then
                     Append (Result, Character'Val (Code));
                  end if;
               end;
            end loop;
            return Ada.Strings.Fixed.Trim (To_String (Result), Ada.Strings.Both);
         end Name_Of;

         --  The fraction at Place times Scale, to the nearest; 0 when there
         --  is none or it is out of Most.
         function Fraction (Place, Scale, Most : Long_Long_Integer) return Long_Long_Integer is
            Top    : constant Long_Long_Integer := (if Place = 0 then 0 else Number (Place, 4));
            Bottom : constant Long_Long_Integer := (if Place = 0 then 0 else Number (Place + 4, 4));
            Result : constant Long_Long_Integer :=
              (if Bottom = 0 then 0 else (Top * Scale + Bottom / 2) / Bottom);
         begin
            return (if Result <= Most then Result else 0);
         end Fraction;

         function Taken_From (Camera : Long_Long_Integer) return Ada.Calendar.Time is
            --  When it was taken, and when it was made digital; the file's
            --  own date, which a later program may have set, is no answer.
            Text   : constant String := Date_Text (Value_Of (Camera, 16#9003#));
            Second : constant String := Date_Text (Value_Of (Camera, 16#9004#));
            Found  : constant String := (if Text (5) = ':' then Text else Second);
         begin
            if Found (5) /= ':' then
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
         end Taken_From;

         --  The maker and the model, which often names the maker itself.
         function Camera_Name (First : Long_Long_Integer) return String is
            Maker : constant String := Name_Of (First, 16#010F#);
            Model : constant String := Name_Of (First, 16#0110#);
            Space : constant Natural := Ada.Strings.Fixed.Index (Maker, " ");
            Word  : constant String := (if Space = 0 then Maker else Maker (Maker'First .. Space - 1));
         begin
            return
              (if Model = "" or else Maker = "" then Maker & Model
               elsif Ada.Strings.Fixed.Head (Model, Word'Length) = Word then Model
               else Maker & " " & Model);
         end Camera_Name;

         --  Degrees, minutes and seconds at a directory's entry Tag, in
         --  millionths of a degree, below 0 where Letter says so.
         function Angle_Of (Directory, Tag : Long_Long_Integer; Negative : Character) return Long_Long_Integer is
            From   : constant Long_Long_Integer := Value_Of (Directory, Tag);
            Mark   : constant String := Name_Of (Directory, Tag - 1);
            Result : constant Long_Long_Integer :=
              (if From = 0 then 0
               else Fraction (From, 1_000_000, 180_000_000)
                    + Fraction (From + 8, 1_000_000, 60_000_000) / 60
                    + Fraction (From + 16, 1_000_000, 60_000_000) / 3_600);
         begin
            return (if Mark'Length > 0 and then Mark (Mark'First) = Negative then -Result else Result);
         end Angle_Of;

         First  : constant Long_Long_Integer := Number (4, 4);
         Camera : constant Long_Long_Integer := Value_Of (First, 16#8769#);
         Place  : constant Long_Long_Integer := Value_Of (First, 16#8825#);
         Result : Details;
      begin
         if Number (2, 2) /= 42 then
            return Result;
         end if;
         Result.Taken := Taken_From (Camera);
         Result.Photo.Camera := To_Unbounded_String (Camera_Name (First));
         Result.Photo.Lens := To_Unbounded_String (Name_Of (Camera, 16#A434#));
         --  Up to an hour.
         Result.Photo.Exposure := Fraction (Value_Of (Camera, 16#829A#), 1_000_000, 3_600_000_000);
         Result.Photo.Aperture := Natural (Fraction (Value_Of (Camera, 16#829D#), 100, 100_000));
         Result.Photo.Sensitivity := Natural (Long_Long_Integer'Min (Value_Of (Camera, 16#8827#), 100_000_000));
         Result.Photo.Focal_Length := Natural (Fraction (Value_Of (Camera, 16#920A#), 10, 1_000_000));
         declare
            Latitude  : constant Long_Long_Integer := Angle_Of (Place, 2, 'S');
            Longitude : constant Long_Long_Integer := Angle_Of (Place, 4, 'W');
         begin
            --  A camera that has not found its place writes zeros.
            if (Latitude /= 0 or else Longitude /= 0)
              and then abs Latitude <= 90_000_000 and then abs Longitude <= 180_000_000
            then
               Result.Photo.Located := True;
               Result.Photo.Latitude := Integer (Latitude);
               Result.Photo.Longitude := Integer (Longitude);
            end if;
         end;
         return Result;
      end Block_At;

      function Opens_Block (Place : Stream_Element_Offset) return Boolean is
        (Place + 3 <= Data'Last
         and then
           (Data (Place .. Place + 3) = [Character'Pos ('I'), Character'Pos ('I'), 42, 0]
            or else Data (Place .. Place + 3) = [Character'Pos ('M'), Character'Pos ('M'), 0, 42]));
   begin
      if Data'Length = 0 then
         return (others => <>);
      elsif Opens_Block (Data'First) then
         return Block_At (Data'First);
      end if;
      --  JPEG and HEIC name the block "Exif" and two zeros, PNG "eXIf".
      for Place in Data'First .. Data'Last - 9 loop
         if Data (Place) in Character'Pos ('E') | Character'Pos ('e')
           and then Data (Place + 3) = Character'Pos ('f')
           and then Data (Place + 1) in Character'Pos ('x') | Character'Pos ('X')
         then
            if Opens_Block (Place + 6) then
               return Block_At (Place + 6);
            elsif Opens_Block (Place + 4) then
               return Block_At (Place + 4);
            end if;
         end if;
      end loop;
      return (others => <>);
   end Details_In;

   function Read (Path : String) return Details is
      use type GNAT.OS_Lib.File_Descriptor;
      File   : GNAT.OS_Lib.File_Descriptor := Files.IO.Fs_Primitives.Open_Regular_Read (Path);
      Data   : Data_Access;
      Filled : Natural := 0;
      Count  : Integer;
      Result : Details;
   begin
      if File = GNAT.OS_Lib.Invalid_FD then
         return Result;
      end if;
      Data := new Stream_Element_Array (1 .. Most_Read);
      while Filled < Most_Read loop
         Count :=
           GNAT.OS_Lib.Read (File, Data (Stream_Element_Offset (Filled) + 1)'Address, Most_Read - Filled);
         exit when Count <= 0;
         Filled := Filled + Count;
      end loop;
      GNAT.OS_Lib.Close (File);
      File := GNAT.OS_Lib.Invalid_FD;
      Result := Details_In (Data (1 .. Stream_Element_Offset (Filled)));
      Free (Data);
      return Result;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Images.Photo_Details");
         if File /= GNAT.OS_Lib.Invalid_FD then
            GNAT.OS_Lib.Close (File);
         end if;
         Free (Data);
         return (others => <>);
   end Read;

end Files.Images.Photo_Details;
