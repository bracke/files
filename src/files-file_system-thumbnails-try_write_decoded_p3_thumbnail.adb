with Files.IO.Capped_Files;
with Files.Images.Netpbm;
separate (Files.File_System.Thumbnails)
   function Try_Write_Decoded_P3_Thumbnail
     (Source_Path : String;
      Size        : Positive;
      Target_Path : String)
      return Boolean
   is
      use type Files.IO.Capped_Files.Read_Status;
      Rgba          : Files.Types.Byte_Vectors.Vector;
      Source_Width  : Natural;
      Source_Height : Natural;
      Status        : Files.IO.Capped_Files.Read_Status;
      Text          : constant String :=
        Files.IO.Capped_Files.Read_Capped
          (Source_Path, Max_Fast_Decode_Source_Bytes, Files.IO.Capped_Files.Refuse_Links, Status);
   begin
      if Status /= Files.IO.Capped_Files.Read_Complete
        or else not Files.Images.Netpbm.Decode_P3
          (Text, Max_Source_Side, Max_Source_Pixels, Source_Width, Source_Height, Rgba)
      then
         return False;
      end if;

      Write_Pixels_As_Ppm (Target_Path, Size, Rgba, Source_Width, Source_Height);
      return True;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.File_System.Thumbnails");
         return False;
   end Try_Write_Decoded_P3_Thumbnail;
