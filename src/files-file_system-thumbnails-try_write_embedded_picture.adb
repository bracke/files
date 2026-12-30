separate (Files.File_System.Thumbnails)
   function Try_Write_Embedded_Picture
     (Source_Path : String;
      Size        : Positive;
      Target_Path : String)
      return Boolean
   is
      Picture : constant Files.Images.Decoded_Image := Embedded_Pictures.Decode (Source_Path, Size);
   begin
      if not Picture.Available then
         return False;
      end if;
      Write_Pixels_As_Ppm (Target_Path, Size, Picture.Pixels, Picture.Width, Picture.Height);
      return True;
   end Try_Write_Embedded_Picture;
