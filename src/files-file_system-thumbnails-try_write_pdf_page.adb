with Pdflib;
with Pdflib.Diagnostics;
with Pdflib.Display_Lists;
with Pdflib.Documents;
with Pdflib.Limits;
with Pdflib.Rendering;

separate (Files.File_System.Thumbnails)
   --  A PDF's thumbnail: its first page, rendered by pdflib to fit the
   --  thumbnail on a white page, as a file manager shows a document. Text
   --  in a standard font the PDF does not carry is drawn with pdflib's URW
   --  substitutes from Set_Pdf_Font_Directory's directory, or left out when
   --  there is none.
   function Try_Write_Pdf_Page
     (Source_Path : String;
      Size        : Positive;
      Target_Path : String)
      return Boolean
   is
      use type Pdflib.Status;
      Doc      : Pdflib.Documents.Document;
      List     : Pdflib.Display_Lists.Display_List;
      Surface  : Pdflib.Rendering.Surface;
      Messages : Pdflib.Diagnostics.Diagnostic_List;
      Result   : Pdflib.Status;
      Options  : Pdflib.Rendering.Render_Options := Pdflib.Rendering.Default_Options;
      Fonts    : constant String := Pdf_Fonts.Get;
      --  A directory that is not there leaves such text out, as none does.
      Font_Set : Pdflib.Status;
   begin
      Pdflib.Documents.Open_File (Doc, Source_Path, Pdflib.Limits.Default_Profile, Result);
      if Result /= Pdflib.Success then
         return False;
      end if;
      if Fonts /= "" then
         Pdflib.Documents.Set_Standard_Font_Directory (Doc, Fonts, Font_Set);
      end if;
      Pdflib.Display_Lists.Build (List, Doc, 1, Messages, Result, Pdflib.Display_Lists.Best_Effort);
      if Result not in Pdflib.Success | Pdflib.Incomplete_Rendering then
         Pdflib.Documents.Close (Doc);
         return False;
      end if;
      Options.Format := Pdflib.Rendering.RGBA8_Premultiplied;
      Options.Background := Pdflib.Rendering.Opaque_White;
      Pdflib.Rendering.Thumbnail (List, Size, Size, Surface, Messages, Result, Options);
      Pdflib.Documents.Close (Doc);
      if Result not in Pdflib.Success | Pdflib.Incomplete_Rendering or else Surface.Is_Empty then
         return False;
      end if;
      declare
         W      : constant Natural := Surface.Width;
         H      : constant Natural := Surface.Height;
         Stride : constant Natural := Surface.Stride;
         Raw    : constant Pdflib.Byte_Array := Surface.Bytes;
         Pixels : Files.Types.Byte_Vectors.Vector;
         Edge   : constant Interfaces.Unsigned_8 := 200;
      begin
         if W = 0 or else H = 0 or else Stride < W * 4 then
            return False;
         end if;
         Pixels.Reserve_Capacity (Ada.Containers.Count_Type (W * H * 4));
         for Y in 0 .. H - 1 loop
            for X in 0 .. W - 1 loop
               declare
                  At_Byte : constant Positive := Raw'First + Y * Stride + X * 4;
                  Border  : constant Boolean := X = 0 or else Y = 0 or else X = W - 1 or else Y = H - 1;
               begin
                  for Channel in 0 .. 2 loop
                     Pixels.Append (if Border then Edge else Raw (At_Byte + Channel));
                  end loop;
                  Pixels.Append (255);
               end;
            end loop;
         end loop;
         Write_Pixels_As_Ppm (Target_Path, Size, Pixels, W, H);
         return True;
      end;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.File_System.Thumbnails");
         if Doc.Is_Open then
            Pdflib.Documents.Close (Doc);
         end if;
         return False;
   end Try_Write_Pdf_Page;
