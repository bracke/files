separate (Files.Images)
function Decode_Image_Data
  (Data     : Ada.Streams.Stream_Element_Array;
   Max_Size : Natural)
   return Decoded_Image
is
   use type Imagelib.Outcome;
   Decoded : Imagelib.Image;
   Status  : Imagelib.Outcome;
   Result  : Decoded_Image;
begin
   if Max_Size > Max_Decoded_Side then
      return Result;
   end if;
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
   return Result;
exception
   when Swallowed : others =>
      Files.Diagnostics.Note (Swallowed, "Files.Images");
      return (others => <>);
end Decode_Image_Data;
