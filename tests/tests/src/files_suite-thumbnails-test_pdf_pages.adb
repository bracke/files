with Ada.Streams.Stream_IO;
with Interfaces;
with Files.Documents;
with Files.File_System.Thumbnails;
with Files_Suite.Listings;
separate (Files_Suite.Thumbnails)
   --  The background listing gives a PDF its first page as its thumbnail
   --  (pdflib); a file named .pdf that is no PDF keeps its icon, and is not
   --  drawn as a text page either. Text in a standard font the PDF does not
   --  carry is drawn with the bundled URW fonts, and left out without them.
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

      --  A one-page PDF drawing Content with Resources, with a correct
      --  cross-reference table.
      function Page_Pdf (Content : String; Resources : String := "<< >>") return String is
         Objects : constant array (1 .. 4) of Ada.Strings.Unbounded.Unbounded_String :=
           [To_Unbounded_String ("<< /Type /Catalog /Pages 2 0 R >>"),
            To_Unbounded_String ("<< /Type /Pages /Kids [3 0 R] /Count 1 >>"),
            To_Unbounded_String
              ("<< /Type /Page /Parent 2 0 R /MediaBox [0 0 200 280] /Contents 4 0 R /Resources "
               & Resources & " >>"),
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
      end Page_Pdf;

      --  How many of a P6 thumbnail's pixels are dark (ink, not paper).
      function Dark_Pixels (Path : String) return Natural is
         use Ada.Streams.Stream_IO;
         File   : File_Type;
         Count  : Natural := 0;
         Byte   : Character;
         Fields : Natural := 0;
         Last   : Character := ' ';
         Red, Green, Blue : Character;
      begin
         Open (File, In_File, Path);
         --  The header: "P6", width, height and maximum, by whitespace.
         while Fields < 4 loop
            Character'Read (Stream (File), Byte);
            if Byte in ' ' | ASCII.LF and then Last not in ' ' | ASCII.LF then
               Fields := Fields + 1;
            end if;
            Last := Byte;
         end loop;
         while not End_Of_File (File) loop
            Character'Read (Stream (File), Red);
            Character'Read (Stream (File), Green);
            Character'Read (Stream (File), Blue);
            if Character'Pos (Red) + Character'Pos (Green) + Character'Pos (Blue) < 3 * 128 then
               Count := Count + 1;
            end if;
         end loop;
         Close (File);
         return Count;
      end Dark_Pixels;

      Hello : constant String :=
        Page_Pdf ("BT /F1 60 Tf 10 120 Td (Hello) Tj ET" & LF,
                  "<< /Font << /F1 << /Type /Font /Subtype /Type1 /BaseFont /Helvetica >> >> >>");

      --  The bundled fonts, as the build leaves them (tools/i18n_bundle).
      function Bundled_Fonts return String is
      begin
         if Ada.Directories.Exists ("../share/pdf-fonts/NimbusSans-Regular.otf") then
            return Ada.Directories.Full_Name ("../share/pdf-fonts");
         elsif Ada.Directories.Exists ("share/pdf-fonts/NimbusSans-Regular.otf") then
            return Ada.Directories.Full_Name ("share/pdf-fonts");
         end if;
         return "";
      end Bundled_Fonts;

      --  Blue bars askew across the page, over every strip it is drawn in.
      Bars : constant String :=
        "0 0 1 rg 10 10 m 190 250 l 180 270 l 5 20 l f 1 0 0 RG 7 w 100 5 m 90 275 l S" & LF;
   begin
      Reset_Root;
      Write_Binary_File (Join (Root, "bars.pdf"), Page_Pdf (Bars));

      --  A page drawn large, in strips on several processors, has the pixels
      --  of its parts drawn in one go; drawn again from the document kept
      --  open, it is the same.
      declare
         Path  : constant String := Join (Root, "bars.pdf");
         Whole : constant Files.Documents.Page_Image := Files.Documents.Draw_Page (Path, 1, 1_000, 1_120);
         Kept  : Files.Documents.Open_Document;
         Again : Files.Documents.Page_Image;
         Row   : constant Natural := 800 * 4;
      begin
         Files_Suite.Support.Assert_Equal (Whole.Image.Width, 800, "the page fills the box's height");
         Files_Suite.Support.Assert_Equal (Whole.Image.Height, 1_120, "and is as high");
         Files.Documents.Draw_Page (Kept, Path, "1", 1, 1_000, 1_120, (others => <>), Again);
         Assert (Files.Documents.Is_Open (Kept), "the document is kept open");
         Assert (Files.Types.Byte_Vectors."=" (Again.Image.Pixels, Whole.Image.Pixels), "a page kept is the same");
         for Part in 0 .. 10 loop
            Files.Documents.Draw_Page
              (Kept, Path, "1", 1, 0, 0,
               (Full_Width => 1_000, Full_Height => 1_120, X => 0, Y => Part * 100, Width => 800, Height => 100),
               Again);
            Files_Suite.Support.Assert_Equal (Again.Image.Height, 100, "a part is as high as asked for");
            Assert
              ((for all Index in 1 .. 100 * Row =>
                  Interfaces."=" (Again.Image.Pixels (Index), Whole.Image.Pixels (Part * 100 * Row + Index))),
               "a page drawn in strips has no seam");
         end loop;
         Files.Documents.Stop (Kept);
         Files.Documents.Draw_Page (Kept, Path, "1", 1, 900, 900, (others => <>), Again);
         Assert (not Again.Image.Available, "a stopped drawing gives no page");
         Files.Documents.Resume (Kept);
         Files.Documents.Draw_Page (Kept, Path, "1", 1, 900, 900, (others => <>), Again);
         Assert (Again.Image.Available, "one resumed does");
      end;
      Write_Binary_File (Join (Root, "square.pdf"), Page_Pdf ("0 0 1 rg 20 20 160 160 re f" & LF));
      Write_File (Join (Root, "fake.pdf"), "not a PDF at all" & LF);
      declare
         Load : constant Files.File_System.Directory_Load_Result :=
           Files_Suite.Listings.Load_Directory_Generating_Thumbnails (Root, Settings);
      begin
         Assert (Has_Thumbnail (Load, "square.pdf"), "a PDF gets its first page as its thumbnail");
         Assert (not Has_Thumbnail (Load, "fake.pdf"), "a file named .pdf that is no PDF keeps its icon");
      end;

      --  Helvetica, not carried by the PDF: drawn with the bundled fonts,
      --  left out without them.
      Write_Binary_File (Join (Root, "hello.pdf"), Hello);
      if Bundled_Fonts /= "" then
         Files.Documents.Set_Font_Directory (Bundled_Fonts);
         declare
            Made : constant Files.File_System.Thumbnails.Thumbnail_Result :=
              Files.File_System.Thumbnails.Generate_Thumbnail (Join (Root, "hello.pdf"), Join (Root, "with-fonts"));
         begin
            Assert (Dark_Pixels (To_String (Made.Thumbnail_Path)) > 20, "a standard font's text is drawn");
         end;
      end if;
      Files.Documents.Set_Font_Directory ("");
      declare
         Made : constant Files.File_System.Thumbnails.Thumbnail_Result :=
           Files.File_System.Thumbnails.Generate_Thumbnail (Join (Root, "hello.pdf"), Join (Root, "no-fonts"));
      begin
         Files_Suite.Support.Assert_Equal
           (Dark_Pixels (To_String (Made.Thumbnail_Path)), 0, "without the fonts such text is left out");
      end;
   end Test_Pdf_Pages;
