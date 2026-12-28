with Files.Documents;

separate (Files.File_System.Thumbnails)
   --  A PDF's thumbnail: its first page, drawn to fit the thumbnail with a
   --  light border, as a file manager shows a document.
   function Try_Write_Pdf_Page
     (Source_Path : String;
      Size        : Positive;
      Target_Path : String)
      return Boolean
   is
      Drawn : Files.Documents.Page_Image := Files.Documents.Draw_Page (Source_Path, 1, Size, Size);
      Image : Files.Images.Decoded_Image renames Drawn.Image;
      Edge  : constant Interfaces.Unsigned_8 := 200;

      procedure Mark_Edge (X, Y : Natural) is
      begin
         for Channel in 1 .. 3 loop
            Image.Pixels.Replace_Element ((Y * Image.Width + X) * 4 + Channel, Edge);
         end loop;
      end Mark_Edge;
   begin
      if not Image.Available then
         return False;
      end if;
      for X in 0 .. Image.Width - 1 loop
         Mark_Edge (X, 0);
         Mark_Edge (X, Image.Height - 1);
      end loop;
      for Y in 0 .. Image.Height - 1 loop
         Mark_Edge (0, Y);
         Mark_Edge (Image.Width - 1, Y);
      end loop;
      Write_Pixels_As_Ppm (Target_Path, Size, Image.Pixels, Image.Width, Image.Height);
      return True;
   end Try_Write_Pdf_Page;
