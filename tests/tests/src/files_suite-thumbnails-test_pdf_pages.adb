with Files_Suite.Listings;
separate (Files_Suite.Thumbnails)
   --  The background listing gives a PDF its first page as its thumbnail
   --  (pdflib); a file named .pdf that is no PDF keeps its icon, and is not
   --  drawn as a text page either.
   procedure Test_Pdf_Pages (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      LF       : constant String := [ASCII.LF];

      function Has_Thumbnail (Load : Files.File_System.Directory_Load_Result; Name : String) return Boolean is
      begin
         for Item of Load.Items loop
            if To_String (Item.Name) = Name then
               return Item.Thumbnail_Available;
            end if;
         end loop;
         return False;
      end Has_Thumbnail;

      --  A one-page PDF whose page is a filled square, with a correct
      --  cross-reference table.
      function Square_Pdf return String is
         Content : constant String := "0 0 1 rg 20 20 160 160 re f" & LF;
         Objects : constant array (1 .. 4) of Ada.Strings.Unbounded.Unbounded_String :=
           [To_Unbounded_String ("<< /Type /Catalog /Pages 2 0 R >>"),
            To_Unbounded_String ("<< /Type /Pages /Kids [3 0 R] /Count 1 >>"),
            To_Unbounded_String
              ("<< /Type /Page /Parent 2 0 R /MediaBox [0 0 200 280] /Contents 4 0 R /Resources << >> >>"),
            To_Unbounded_String
              ("<< /Length" & Natural'Image (Content'Length) & " >>" & LF & "stream" & LF & Content & "endstream")];
         Text    : Ada.Strings.Unbounded.Unbounded_String := To_Unbounded_String ("%PDF-1.4" & LF);
         Offsets : array (1 .. 4) of Natural;

         function Ten (Value : Natural) return String is
            Image : constant String := Natural'Image (Value);
            Digits_Only : constant String := Image (Image'First + 1 .. Image'Last);
         begin
            return [1 .. 10 - Digits_Only'Length => '0'] & Digits_Only;
         end Ten;
      begin
         for Index in Objects'Range loop
            Offsets (Index) := Length (Text);
            Append (Text, Natural'Image (Index) (2 .. Natural'Image (Index)'Last) & " 0 obj" & LF
                    & To_String (Objects (Index)) & LF & "endobj" & LF);
         end loop;
         declare
            Xref_At : constant Natural := Length (Text);
         begin
            Append (Text, "xref" & LF & "0 5" & LF & "0000000000 65535 f " & LF);
            for Offset of Offsets loop
               Append (Text, Ten (Offset) & " 00000 n " & LF);
            end loop;
            Append (Text, "trailer" & LF & "<< /Size 5 /Root 1 0 R >>" & LF & "startxref" & LF
                    & Natural'Image (Xref_At) (2 .. Natural'Image (Xref_At)'Last) & LF & "%%EOF" & LF);
         end;
         return To_String (Text);
      end Square_Pdf;
   begin
      Reset_Root;
      Write_File (Join (Root, "square.pdf"), Square_Pdf);
      Write_File (Join (Root, "fake.pdf"), "not a PDF at all" & LF);
      declare
         Load : constant Files.File_System.Directory_Load_Result :=
           Files_Suite.Listings.Load_Directory_Generating_Thumbnails (Root, Settings);
      begin
         Assert (Has_Thumbnail (Load, "square.pdf"), "a PDF gets its first page as its thumbnail");
         Assert (not Has_Thumbnail (Load, "fake.pdf"), "a file named .pdf that is no PDF keeps its icon");
      end;
   end Test_Pdf_Pages;
