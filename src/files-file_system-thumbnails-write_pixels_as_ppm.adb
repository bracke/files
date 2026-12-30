with Interfaces;
with Files.Images.Netpbm;
with Guikit.Picture_Scaling;
with Guikit.Shared_Bytes;
separate (Files.File_System.Thumbnails)
--  Write the thumbnail as a binary P6 image: a 64x64 thumbnail takes 12 KB,
--  and the loader on the directory-listing path reads its pixels as bytes.
--
--  Stream_IO rather than Text_IO, and not only for the line endings:
--  Alire's switches carry -gnatW8, so Text_IO would try to encode every
--  pixel byte above 127 as UTF-8 on the way out and corrupt the image.
--  Load_Cached_Thumbnail reads ASCII P3 caches too.
procedure Write_Pixels_As_Ppm
  (Target_Path   : String;
   Size          : Positive;
   Pixels        : Files.Types.Byte_Vectors.Vector;
   Source_Width  : Natural;
   Source_Height : Natural)
is
   use Ada.Streams;

   --  The source fitted into Size x Size with its proportions kept: the
   --  longer side is Size, the shorter one scaled by the same factor.
   Longest  : constant Positive := Positive'Max (1, Natural'Max (Source_Width, Source_Height));
   Out_W    : constant Positive :=
     (if Source_Width >= Source_Height then Size else Positive'Max (1, Source_Width * Size / Longest));
   Out_H    : constant Positive :=
     (if Source_Height >= Source_Width then Size else Positive'Max (1, Source_Height * Size / Longest));

   --  Averaged where it shrinks: taking every so many pixels lost thin lines.
   Picture  : constant Guikit.Shared_Bytes.Bytes :=
     Guikit.Picture_Scaling.Scaled
       (Guikit.Shared_Bytes.To_Shared (Pixels), Source_Width, Source_Height, Out_W, Out_H);

   Output : Stream_IO.File_Type;
   Row_Bytes : Stream_Element_Array (1 .. Stream_Element_Offset (Out_W) * 3);

   function Against_White
     (Channel, Alpha : Interfaces.Unsigned_8) return Stream_Element is
     (Stream_Element
        ((Natural (Channel) * Natural (Alpha) + 255 * (255 - Natural (Alpha)) + 127) / 255));
begin
   Hostkit.Fs.Create_Stream (Output, Stream_IO.Out_File, Target_Path);
   Stream_IO.Write (Output, Files.Images.Netpbm.P6_Header (Out_W, Out_H));

   for Row in 0 .. Out_H - 1 loop
      for Column in 0 .. Out_W - 1 loop
         declare
            At_Red        : constant Positive := (Row * Out_W + Column) * 4 + 1;
            Alpha         : constant Interfaces.Unsigned_8 := Picture.Element (At_Red + 3);
            At_Byte       : constant Stream_Element_Offset :=
              Stream_Element_Offset (Column) * 3 + 1;
         begin
            --  PPM has no alpha channel. Composite rather than exposing
            --  arbitrary RGB values hidden beneath transparent pixels.
            Row_Bytes (At_Byte)     := Against_White (Picture.Element (At_Red), Alpha);
            Row_Bytes (At_Byte + 1) := Against_White (Picture.Element (At_Red + 1), Alpha);
            Row_Bytes (At_Byte + 2) := Against_White (Picture.Element (At_Red + 2), Alpha);
         end;
      end loop;

      Stream_IO.Write (Output, Row_Bytes);
   end loop;

   Stream_IO.Close (Output);
exception
   when others =>
      if Stream_IO.Is_Open (Output) then
         Stream_IO.Close (Output);
      end if;
      raise;
end Write_Pixels_As_Ppm;
