separate (Files.Images)
function Decode_Image_To_Pixels
  (Path     : String;
   Max_Size : Natural)
   return Decoded_Image
is
   use type GNAT.OS_Lib.File_Descriptor;
   use type Imagelib.Outcome;
   Descriptor : GNAT.OS_Lib.File_Descriptor := GNAT.OS_Lib.Invalid_FD;
   Buffer     : Ada.Streams.Stream_Element_Array (1 .. Files.Types.IO_Chunk_Bytes);
   Bytes_Read : Integer;
   Source     : Files.Types.Byte_Vectors.Vector;
   Result     : Decoded_Image;

   procedure Clean is
   begin
      if Descriptor /= GNAT.OS_Lib.Invalid_FD then
         GNAT.OS_Lib.Close (Descriptor);
         Descriptor := GNAT.OS_Lib.Invalid_FD;
      end if;
   end Clean;
begin
   if Max_Size > Max_Decoded_Side then
      return Result;
   end if;

   --  Opened as files opens what it reads (a regular file, no FIFO to
   --  block on), and read whole, at most Max_Decode_Source_Bytes.
   Descriptor := Files.IO.Fs_Primitives.Open_Regular_Read (Path);
   if Descriptor = GNAT.OS_Lib.Invalid_FD then
      return Result;
   end if;
   loop
      Bytes_Read := GNAT.OS_Lib.Read (Descriptor, Buffer'Address, Integer (Buffer'Length));
      if Bytes_Read < 0 or else Bytes_Read > Max_Decode_Source_Bytes - Natural (Source.Length) then
         Clean;
         return Result;
      end if;
      exit when Bytes_Read = 0;
      --  The first block decides before the rest is read: a PNG's IHDR past
      --  the file bounds is refused here, unread past its header.
      if Source.Is_Empty
        and then not Declared_Extent_Allowed
          (Buffer (Buffer'First .. Buffer'First + Ada.Streams.Stream_Element_Offset (Bytes_Read) - 1))
      then
         Clean;
         Result.Extent_Refused := True;
         return Result;
      end if;
      for I in Buffer'First .. Buffer'First + Ada.Streams.Stream_Element_Offset (Bytes_Read) - 1 loop
         Source.Append (Interfaces.Unsigned_8 (Buffer (I)));
      end loop;
   end loop;
   Clean;

   declare
      Data    : Imagelib.Byte_Array (1 .. Ada.Streams.Stream_Element_Offset (Source.Length));
      Decoded : Imagelib.Image;
      Status  : Imagelib.Outcome;
   begin
      for I in Data'Range loop
         Data (I) := Ada.Streams.Stream_Element (Source.Element (Source.First_Index + Natural (I) - 1));
      end loop;
      Source.Clear;
      --  Any format's declared extent past the file bounds is refused from
      --  its header, before imagelib allocates for it; a larger image within
      --  them is scaled down to Max_Size, or kept as it is for Own_Size
      --  (imagelib's 0 too).
      Imagelib.Decode
        (Data, Decoded, Status,
         Max_Side => Max_Size,
         Bounds   => (Max_Source_Side   => Max_File_Source_Side,
                      Max_Source_Pixels => Max_File_Source_Pixels,
                      Max_Input_Bytes   => Max_Decode_Source_Bytes));
      if Status = Imagelib.Over_Limit then
         Result.Extent_Refused := True;
      elsif Status = Imagelib.Decoded
        and then (Max_Size = Own_Size
                  or else (Decoded.Width <= Max_Size and then Decoded.Height <= Max_Size))
      then
         Result := To_Decoded (Decoded);
         declare
            Width, Height : Natural;
         begin
            if Imagelib.Extent (Data, Width, Height) then
               --  A photo turned upright lies the other way in its file.
               if (Width > Height and then Decoded.Width < Decoded.Height)
                 or else (Width < Height and then Decoded.Width > Decoded.Height)
               then
                  Result.Source_Width := Height;
                  Result.Source_Height := Width;
               else
                  Result.Source_Width := Width;
                  Result.Source_Height := Height;
               end if;
            end if;
         end;
      end if;
   end;
   return Result;
exception
   when Swallowed : others =>
      Files.Diagnostics.Note (Swallowed, "Files.Images");
      Clean;
      return (Available => False, Width => 0, Height => 0,
              Pixels => Files.Types.Byte_Vectors.Empty_Vector, others => <>);
end Decode_Image_To_Pixels;
