separate (Files.Images)
function Decode_Image_Bytes
  (Data : Ada.Streams.Stream_Element_Array)
   return Decoded_Image
is
   use type Imagelib.Outcome;
   Declared_Width, Declared_Height : Natural := 0;
   Decoded : Imagelib.Image;
   Status  : Imagelib.Outcome;
   Result  : Decoded_Image;
begin
   --  The declared extent is checked first, against the in-memory bounds,
   --  so a compressed image cannot force an allocation larger than they
   --  allow; imagelib checks it again against the same bounds.
   if not Image_Bytes_Extent (Data, Declared_Width, Declared_Height) then
      return Result;
   end if;

   Imagelib.Decode
     (Data, Decoded, Status,
      Bounds => (Imagelib.Default_Limits with delta
                   Max_Source_Side   => Max_Memory_Source_Side,
                   Max_Source_Pixels => Max_Source_Pixels));
   --  The image decoded must be the one the header declared.
   if Status = Imagelib.Decoded
     and then Decoded.Width = Declared_Width
     and then Decoded.Height = Declared_Height
   then
      Result := To_Decoded (Decoded);
   end if;
   return Result;
exception
   when Swallowed : others =>
      Files.Diagnostics.Note (Swallowed, "Files.Images");
      return (Available => False, Width => 0, Height => 0,
              Pixels => Files.Types.Byte_Vectors.Empty_Vector, Extent_Refused => False, Source_Side => 0);
end Decode_Image_Bytes;
