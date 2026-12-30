separate (Files.File_System.Embedded_Pictures)
function Scene_Preview (Path : String; Max_Size : Natural) return Files.Images.Decoded_Image is
   use Byte_Reader;
   use type Ada.Streams.Stream_Element_Array;
   use type Ada.Streams.Stream_Element_Offset;

   --  The preview is one of the first blocks of the scene.
   Most_Read : constant := 512 * 1024;

   File : Reader;

   --  The scene's first bytes, unpacked where it was saved compressed.
   function Beginning return Byte_Array is
      Head : constant Byte_Array := Bytes (File, 0, 4);
   begin
      if Head'Length = 4 and then Head = [16#28#, 16#B5#, 16#2F#, 16#FD#] then
         declare
            use type Zlib.Status_Code;
            Status  : Zlib.Status_Code := Zlib.Ok;
            Length  : Natural := Most_Read;
         begin
            --  A range past the scene's end is refused: a shorter one, then.
            loop
               declare
                  Data : constant Zlib.Byte_Array := Zlib.Zstd_Read_File_Range (Path, 0, Length, Status);
               begin
                  if Status = Zlib.Ok then
                     return Result : Byte_Array (1 .. Data'Length) do
                        for Index in Data'Range loop
                           Result (Ada.Streams.Stream_Element_Offset (Index - Data'First) + 1) :=
                             Ada.Streams.Stream_Element (Data (Index));
                        end loop;
                     end return;
                  end if;
               end;
               Length := Length / 2;
               exit when Length < 40_000;
            end loop;
         end;
      end if;
      return Bytes (File, 0, Natural (Long_Long_Integer'Min (File.Size, Most_Read)));
   end Beginning;
begin
   Open (File, Path);
   declare
      Data  : constant Byte_Array := Beginning;
      --  "BLENDER", then the pointers' width and the byte order; since
      --  version 5 the header's length and the format's version between them.
      Start : constant String := Text (Data (1 .. Ada.Streams.Stream_Element_Offset'Min (17, Data'Last)));
      Newer : constant Boolean := Start'Length = 17 and then Start (8) in '0' .. '9';
      Big   : constant Boolean := Start'Length >= 9 and then Start (9) = 'V';
      Head  : constant Ada.Streams.Stream_Element_Offset :=
        (if Newer then 32 elsif Start'Length >= 8 and then Start (8) = '_' then 20 else 24);
      Block : Ada.Streams.Stream_Element_Offset := (if Newer then 18 else 13);

      function U32 (At_Byte : Ada.Streams.Stream_Element_Offset) return Long_Long_Integer is
        (if Big
         then Long_Long_Integer (Data (At_Byte)) * 2 ** 24 + Long_Long_Integer (Data (At_Byte + 1)) * 2 ** 16
              + Long_Long_Integer (Data (At_Byte + 2)) * 2 ** 8 + Long_Long_Integer (Data (At_Byte + 3))
         else Long_Long_Integer (Data (At_Byte + 3)) * 2 ** 24 + Long_Long_Integer (Data (At_Byte + 2)) * 2 ** 16
              + Long_Long_Integer (Data (At_Byte + 1)) * 2 ** 8 + Long_Long_Integer (Data (At_Byte)));

      Size, Width, Height : Long_Long_Integer;
      Result : Files.Images.Decoded_Image;
   begin
      if not Files.Text_Basics.Starts_With (Start, "BLENDER") then
         return Result;
      end if;
      for Number in 1 .. 64 loop
         exit when Block + Head + 8 > Data'Last;
         --  A newer block's length is 8 bytes, after its code, type and
         --  address; its upper half is 0 for what fits here.
         Size := U32 (Block + (if Newer then 16 else 4));
         if Text (Data (Block .. Block + 3)) = "TEST" then
            Width := U32 (Block + Head);
            Height := U32 (Block + Head + 4);
            exit when Width not in 1 .. 1_024 or else Height not in 1 .. 1_024
              or else Width * Height * 4 > Long_Long_Integer (Data'Last - Block - Head - 7);
            Result.Pixels.Set_Length (Ada.Containers.Count_Type (Width * Height * 4));
            --  Its rows go from the bottom up.
            for Row in 0 .. Natural (Height) - 1 loop
               for Index in 0 .. Natural (Width) * 4 - 1 loop
                  Result.Pixels.Replace_Element
                    (Result.Pixels.First_Index + Row * Natural (Width) * 4 + Index,
                     Interfaces.Unsigned_8
                       (Data (Block + Head + 8
                              + Ada.Streams.Stream_Element_Offset
                                  ((Natural (Height) - 1 - Row) * Natural (Width) * 4 + Index))));
               end loop;
            end loop;
            Result.Width := Natural (Width);
            Result.Height := Natural (Height);
            Result.Available := True;
            Fit (Result, Max_Size);
            exit;
         end if;
         exit when Size > Long_Long_Integer (Data'Last);
         Block := Block + Head + Ada.Streams.Stream_Element_Offset (Size);
      end loop;
      return Result;
   end;
end Scene_Preview;
