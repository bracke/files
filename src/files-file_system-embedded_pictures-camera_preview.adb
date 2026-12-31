separate (Files.File_System.Embedded_Pictures)
function Camera_Preview (Path : String; Max_Size : Natural) return Files.Images.Decoded_Image is
   use Byte_Reader;
   use type Ada.Streams.Stream_Element;
   use type Ada.Streams.Stream_Element_Array;
   use type Ada.Streams.Stream_Element_Offset;

   --  Larger is no preview.
   Max_Bytes : constant := 32 * 1024 * 1024;
   --  A preview this large is sharp enough for a thumbnail.
   Enough    : constant := 40_000;

   type Candidate is record
      Offset, Length : Long_Long_Integer := 0;
   end record;

   Found       : array (1 .. 16) of Candidate;
   Found_Count : Natural := 0;
   File        : Reader;
   --  How the photo is to be turned, as the raw file's first directory says.
   Orientation : Long_Long_Integer := 1;

   procedure Note (Offset, Length : Long_Long_Integer) is
      Mark : constant Byte_Array := Bytes (File, Offset, 3);
   begin
      if Found_Count < Found'Last and then Length in 1 .. Max_Bytes
        and then Mark'Length = 3 and then Mark = [16#FF#, 16#D8#, 16#FF#]
        and then not (for some Item of Found (1 .. Found_Count) => Item.Offset = Offset)
      then
         Found_Count := Found_Count + 1;
         Found (Found_Count) := (Offset, Long_Long_Integer'Min (Length, File.Size - Offset));
      end if;
   end Note;

   --  A TIFF file's directories, as most raw formats are laid out: every JPEG
   --  they point to is a candidate.
   procedure Read_Tiff is
      Big       : constant Boolean := Text (Bytes (File, 0, 2)) = "MM";
      Remaining : Natural := 32;

      function U16 (Offset : Long_Long_Integer) return Long_Long_Integer is (Number (File, Offset, 2, Big));
      function U32 (Offset : Long_Long_Integer) return Long_Long_Integer is (Number (File, Offset, 4, Big));

      procedure Read_Directory (Start : Long_Long_Integer; Is_First : Boolean) is
         Count        : constant Long_Long_Integer := U16 (Start);
         Strip, Strip_Length, Jpeg, Jpeg_Length : Long_Long_Integer := 0;
      begin
         if Start < 8 or else Count not in 1 .. 512 or else Remaining = 0 then
            return;
         end if;
         Remaining := Remaining - 1;
         for Index in 0 .. Count - 1 loop
            declare
               At_Entry : constant Long_Long_Integer := Start + 2 + 12 * Index;
               Short    : constant Boolean := U16 (At_Entry + 2) = 3;
               Values   : constant Long_Long_Integer := U32 (At_Entry + 4);
               Value    : constant Long_Long_Integer := (if Short then U16 (At_Entry + 8) else U32 (At_Entry + 8));
            begin
               case U16 (At_Entry) is
                  when 16#0111# => Strip := (if Values = 1 then Value else 0);
                  when 16#0117# => Strip_Length := (if Values = 1 then Value else 0);
                  when 16#0201# => Jpeg := Value;
                  when 16#0202# => Jpeg_Length := Value;
                  when 16#0112# =>
                     if Is_First then
                        Orientation := Value;
                     end if;
                  --  Panasonic keeps the picture itself as an entry's bytes.
                  when 16#002E# => Note (Value, Values);
                  when 16#014A# =>
                     if Values = 1 then
                        Read_Directory (Value, Is_First => False);
                     else
                        for Sub in 0 .. Long_Long_Integer'Min (Values, 8) - 1 loop
                           Read_Directory (U32 (Value + 4 * Sub), Is_First => False);
                        end loop;
                     end if;
                  when others => null;
               end case;
            end;
         end loop;
         Note (Strip, Strip_Length);
         Note (Jpeg, Jpeg_Length);
         Read_Directory (U32 (Start + 2 + 12 * Count), Is_First => False);
      end Read_Directory;
   begin
      Read_Directory (U32 (4), Is_First => True);
   end Read_Tiff;

   --  Canon's CR3 is a file of boxes: the preview is in one of its own, and
   --  what the camera noted of the photo in a box within the "moov" box.
   procedure Read_Boxes is
      Notes_Box   : constant Byte_Array :=
        [16#85#, 16#C0#, 16#B6#, 16#87#, 16#82#, 16#0F#, 16#11#, 16#E0#,
         16#81#, 16#11#, 16#F4#, 16#CE#, 16#46#, 16#2B#, 16#6A#, 16#48#];
      Preview_Box : constant Byte_Array :=
        [16#EA#, 16#F4#, 16#2B#, 16#5E#, 16#1C#, 16#98#, 16#4B#, 16#88#,
         16#B9#, 16#FB#, 16#B7#, 16#DC#, 16#40#, 16#6E#, 16#4D#, 16#16#];
      Start : Long_Long_Integer := 0;
      Size  : Long_Long_Integer;

      --  The orientation in the first directory of the TIFF data at Start.
      procedure Read_Orientation (Start : Long_Long_Integer) is
         Big       : constant Boolean := Text (Bytes (File, Start, 2)) = "MM";
         Directory : constant Long_Long_Integer := Start + Number (File, Start + 4, 4, Big);
         Count     : constant Long_Long_Integer := Number (File, Directory, 2, Big);
      begin
         for Index in 0 .. Long_Long_Integer'Min (Count, 512) - 1 loop
            if Number (File, Directory + 2 + 12 * Index, 2, Big) = 16#0112# then
               Orientation := Number (File, Directory + 2 + 12 * Index + 8, 2, Big);
               return;
            end if;
         end loop;
      end Read_Orientation;

      --  Look for the notes in the boxes from First up to Stop: in the
      --  camera's own box, whose "CMT1" is the photo's first directory.
      procedure Read_Notes (First, Stop : Long_Long_Integer) is
         Start : Long_Long_Integer := First;
         Size  : Long_Long_Integer;
      begin
         for Box in 1 .. 64 loop
            Size := Number (File, Start, 4, True);
            exit when Size < 8 or else Size > Stop - Start;
            if Text (Bytes (File, Start + 4, 4)) = "CMT1" then
               Read_Orientation (Start + 8);
               return;
            elsif Text (Bytes (File, Start + 4, 4)) = "uuid" and then Bytes (File, Start + 8, 16) = Notes_Box then
               Read_Notes (Start + 24, Start + Size);
               return;
            end if;
            Start := Start + Size;
         end loop;
      end Read_Notes;
   begin
      for Box in 1 .. 64 loop
         Size := Number (File, Start, 4, True);
         if Size = 1 then
            Size := Number (File, Start + 8, 8, True);
         end if;
         exit when Size < 8 or else Size > File.Size - Start;
         if Text (Bytes (File, Start + 4, 4)) = "moov" then
            Read_Notes (Start + 8, Start + Size);
         elsif Text (Bytes (File, Start + 4, 4)) = "uuid" and then Bytes (File, Start + 8, 16) = Preview_Box then
            declare
               Head : constant Byte_Array :=
                 Bytes (File, Start + 24, Natural (Long_Long_Integer'Min (128, Size - 24)));
            begin
               for Index in Head'First .. Head'Last - 2 loop
                  if Head (Index) = 16#FF# and then Head (Index + 1) = 16#D8# and then Head (Index + 2) = 16#FF# then
                     Note (Start + 24 + Long_Long_Integer (Index - Head'First),
                           Size - 24 - Long_Long_Integer (Index - Head'First));
                     return;
                  end if;
               end loop;
            end;
         end if;
         Start := Start + Size;
      end loop;
   end Read_Boxes;

   --  The next one to try: for a thumbnail the smallest that is sharp enough,
   --  else the largest; 0 when none is left.
   function Next return Natural is
      Small  : constant Boolean := Max_Size in 1 .. Files.File_System.Thumbnails.Thumbnail_Size;
      Result : Natural := 0;
   begin
      if Small then
         for Index in 1 .. Found_Count loop
            if Found (Index).Length >= Enough
              and then (Result = 0 or else Found (Index).Length < Found (Result).Length)
            then
               Result := Index;
            end if;
         end loop;
      end if;
      if Result = 0 then
         for Index in 1 .. Found_Count loop
            if Found (Index).Length > 0
              and then (Result = 0 or else Found (Index).Length > Found (Result).Length)
            then
               Result := Index;
            end if;
         end loop;
      end if;
      return Result;
   end Next;

begin
   Open (File, Path);
   if Text (Bytes (File, 0, 15)) = "FUJIFILMCCD-RAW" then
      Note (Number (File, 84, 4, True), Number (File, 88, 4, True));
   elsif Text (Bytes (File, 4, 4)) = "ftyp" then
      Read_Boxes;
   elsif Text (Bytes (File, 0, 2)) in "II" | "MM" then
      Read_Tiff;
   end if;
   loop
      declare
         Index : constant Natural := Next;
      begin
         exit when Index = 0;
         declare
            Data   : constant Byte_Array := Bytes (File, Found (Index).Offset, Natural (Found (Index).Length));
            Result : Files.Images.Decoded_Image := Files.Images.Decode_Image_Data (Data, Max_Size);
         begin
            if Result.Available then
               --  A preview with a photo's own notes was turned by them.
               if Data'Length > 10 and then Text (Data (7 .. 10)) /= "Exif" then
                  Turn (Result, Natural (Long_Long_Integer'Min (Orientation, 9)));
               end if;
               return Result;
            end if;
         end;
         Found (Index).Length := 0;
      end;
   end loop;
   return (others => <>);
end Camera_Preview;
