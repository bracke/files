with Files.File_System.Embedded_Pictures;
with Files.File_System.Thumbnails;
with Files.Images;
with Files.Quick_Look.Preparation;
with Files_Suite.Listings;
separate (Files_Suite.Thumbnails)
   --  Raw photos, Photoshop drawings, Blender scenes, office documents and
   --  comic books have the picture their format keeps as their thumbnail; a
   --  cut-short one has none, and a text named as one of them stays a text.
   procedure Test_Pictures_Laid_Out (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Quick_Look.Content_Kind;
      use type Zlib.Status_Code;

      Red_Jpeg : constant String := Files_Suite.Support.Images.Red_Jpeg_8x8;
      Zeros    : constant String (1 .. 64) := [others => ASCII.NUL];

      --  A number's bytes, most significant first, or least.
      function U32 (Value : Natural; Big : Boolean := True) return String is
         Bytes : constant String := Files_Suite.Support.Images.Be32 (Interfaces.Unsigned_32 (Value));
      begin
         return (if Big then Bytes else [Bytes (4), Bytes (3), Bytes (2), Bytes (1)]);
      end U32;

      function U16 (Value : Natural; Big : Boolean := True) return String is
         Bytes : constant String := U32 (Value);
      begin
         return (if Big then [Bytes (3), Bytes (4)] else [Bytes (4), Bytes (3)]);
      end U16;

      --  A raw photo as most cameras lay it out: a TIFF directory pointing to
      --  a second one, which points to the preview.
      function Raw_Photo (Big : Boolean) return String is
         function Row (Tag, Value : Natural) return String is
           (U16 (Tag, Big) & U16 (4, Big) & U32 (1, Big) & U32 (Value, Big));
      begin
         return (if Big then "MM" else "II") & U16 (42, Big) & U32 (8, Big)
           & U16 (1, Big) & Row (16#014A#, 26) & U32 (0, Big)
           & U16 (2, Big) & Row (16#0201#, 56) & Row (16#0202#, Red_Jpeg'Length) & U32 (0, Big) & Red_Jpeg;
      end Raw_Photo;

      --  A Photoshop file of 4 x 2 pixels, its finished picture as Data.
      function Drawing (Channels, Mode : Natural; Data : String; Resources : String := "") return String is
        ("8BPS" & U16 (1) & Zeros (1 .. 6) & U16 (Channels) & U32 (2) & U32 (4) & U16 (8) & U16 (Mode)
         & U32 (0) & U32 (Resources'Length) & Resources & U32 (0) & Data);

      Full  : constant String (1 .. 8) := [others => Character'Val (255)];
      --  A row of four 255s, packed; and one of four zeros, as it is.
      Run   : constant String := Character'Val (253) & Character'Val (255);
      Plain : constant String := Character'Val (3) & Zeros (1 .. 4);

      --  A Blender scene with a preview of 1 x 2 pixels, red above green.
      function Scene (Newer : Boolean) return String is
         Pixels : constant String :=
           U32 (1, False) & U32 (2, False)
           & ASCII.NUL & Character'Val (255) & ASCII.NUL & Character'Val (255)
           & Character'Val (255) & ASCII.NUL & ASCII.NUL & Character'Val (255);
         Head   : constant String :=
           (if Newer then "BLENDER17-01v0500" else "BLENDER-v300");

         function Block (Code, Data : String) return String is
           (if Newer
            then Code & Zeros (1 .. 12) & U32 (Data'Length, False) & Zeros (1 .. 12) & Data
            else Code & U32 (Data'Length, False) & Zeros (1 .. 16) & Data);
      begin
         return Head & Block ("REND", "12345678") & Block ("TEST", Pixels);
      end Scene;

      procedure Write_Archive (Name, Entry_Name, Holds : String; Other, Other_Holds : String) is
         Status : Zlib.Status_Code;
      begin
         Write_Binary_File (Join (Root, "parts/a"), Holds);
         Write_Binary_File (Join (Root, "parts/b"), Other_Holds);
         Zlib.ZIP_Files
           ([To_Unbounded_String (Join (Root, "parts/a")), To_Unbounded_String (Join (Root, "parts/b"))],
            Join (Root, Name), [To_Unbounded_String (Entry_Name), To_Unbounded_String (Other)], Status => Status);
         Assert (Status = Zlib.Ok, Name & " is written");
      end Write_Archive;

      --  The picture found in Name begins red: nothing of the others, or of
      --  the noise a JPEG adds, comes near.
      procedure Assert_Red (Name : String; Width, Height : Natural) is
         Picture : constant Files.Images.Decoded_Image :=
           Files.File_System.Embedded_Pictures.Decode
             (Join (Root, Name), Files.File_System.Thumbnails.Thumbnail_Size);
      begin
         Assert (Picture.Available, Name & " has a picture");
         Assert (Picture.Width = Width and then Picture.Height = Height,
                 Name & " is as large as its picture, not" & Picture.Width'Image & " x" & Picture.Height'Image);
         Assert
           (Picture.Pixels.Element (Picture.Pixels.First_Index) > 240
            and then Picture.Pixels.Element (Picture.Pixels.First_Index + 1) < 16
            and then Picture.Pixels.Element (Picture.Pixels.First_Index + 2) < 16
            and then Picture.Pixels.Element (Picture.Pixels.First_Index + 3) = 255,
            Name & " shows its picture");
      end Assert_Red;

      procedure Assert_Nothing (Name : String) is
      begin
         Assert
           (not Files.File_System.Embedded_Pictures.Decode
                  (Join (Root, Name), Files.File_System.Thumbnails.Thumbnail_Size).Available,
            Name & " shows nothing");
      end Assert_Nothing;

      Load : Files.File_System.Directory_Load_Result;

      function Item_Named (Name : String) return Files.Items.Directory_Item is
      begin
         for Item of Load.Items loop
            if To_String (Item.Name) = Name then
               return Item;
            end if;
         end loop;
         Assert (False, "the listing shows " & Name);
         return (others => <>);
      end Item_Named;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Join (Root, "parts"));

      Write_Binary_File (Join (Root, "big.nef"), Raw_Photo (Big => True));
      Write_Binary_File (Join (Root, "little.arw"), Raw_Photo (Big => False));
      Write_Binary_File
        (Join (Root, "fuji.raf"),
         "FUJIFILMCCD-RAW " & Zeros & Zeros (1 .. 4) & U32 (92) & U32 (Red_Jpeg'Length) & Red_Jpeg);
      declare
         Preview : constant String :=
           "uuid" & Character'Val (16#EA#) & Character'Val (16#F4#) & Character'Val (16#2B#) & Character'Val (16#5E#)
           & Character'Val (16#1C#) & Character'Val (16#98#) & Character'Val (16#4B#) & Character'Val (16#88#)
           & Character'Val (16#B9#) & Character'Val (16#FB#) & Character'Val (16#B7#) & Character'Val (16#DC#)
           & Character'Val (16#40#) & Character'Val (16#6E#) & Character'Val (16#4D#) & Character'Val (16#16#)
           & Zeros (1 .. 32) & Red_Jpeg;
      begin
         Write_Binary_File
           (Join (Root, "canon.cr3"), U32 (16) & "ftypcrx " & Zeros (1 .. 4) & U32 (Preview'Length + 4) & Preview);
      end;
      Assert_Red ("big.nef", 8, 8);
      Assert_Red ("little.arw", 8, 8);
      Assert_Red ("fuji.raf", 8, 8);
      Assert_Red ("canon.cr3", 8, 8);

      Write_Binary_File (Join (Root, "plain.psd"), Drawing (3, 3, U16 (0) & Full & Zeros (1 .. 16)));
      Write_Binary_File
        (Join (Root, "packed.psd"),
         Drawing (3, 3, U16 (1) & U16 (2) & U16 (2) & U16 (5) & U16 (5) & U16 (5) & U16 (5)
                        & Run & Run & Plain & Plain & Plain & Plain));
      --  Inks: no cyan, all of magenta and yellow, no black.
      Write_Binary_File
        (Join (Root, "inks.psd"), Drawing (4, 4, U16 (0) & Full & Zeros (1 .. 16) & Full));
      --  A mode not drawn here leaves the small preview.
      Write_Binary_File
        (Join (Root, "lab.psd"),
         Drawing (3, 9, U16 (0) & Zeros (1 .. 24),
                  "8BIM" & U16 (1036) & U16 (0) & U32 (28 + Red_Jpeg'Length) & Zeros (1 .. 28) & Red_Jpeg));
      Write_Binary_File (Join (Root, "short.psd"), Drawing (3, 3, U16 (0) & Full));
      Assert_Red ("plain.psd", 4, 2);
      Assert_Red ("packed.psd", 4, 2);
      Assert_Red ("inks.psd", 4, 2);
      Assert_Red ("lab.psd", 8, 8);
      Assert_Nothing ("short.psd");

      Write_Binary_File (Join (Root, "old.blend"), Scene (Newer => False));
      Write_Binary_File (Join (Root, "new.blend"), Scene (Newer => True));
      Write_Binary_File (Join (Root, "short.blend"), Scene (Newer => False) (1 .. 70));
      Assert_Red ("old.blend", 1, 2);
      Assert_Red ("new.blend", 1, 2);
      Assert_Nothing ("short.blend");

      Write_Archive ("letter.docx", "docProps/thumbnail.jpeg", Red_Jpeg, "word/document.xml", "x");
      Write_Archive ("plain.xlsx", "a.jpg", Red_Jpeg, "xl/workbook.xml", "x");
      Write_Archive ("report.pages", "preview.jpg", Red_Jpeg, "Index/Document.iwa", "x");
      Write_Archive ("comic.cbz", "page 01.jpg", Red_Jpeg, "__MACOSX/page 00.jpg", "x");
      Assert_Red ("letter.docx", 8, 8);
      Assert_Nothing ("plain.xlsx");
      Assert_Red ("report.pages", 8, 8);
      Assert_Red ("comic.cbz", 8, 8);

      --  Larger than asked for: scaled down to fit.
      declare
         Small : constant Files.Images.Decoded_Image :=
           Files.File_System.Embedded_Pictures.Decode (Join (Root, "plain.psd"), 2);
      begin
         Assert (Small.Available and then Small.Width = 2 and then Small.Height = 1, "a drawing is scaled to fit");
         Assert (Small.Source_Width = 4 and then Small.Source_Height = 2, "and its own size is known");
      end;

      Write_Binary_File (Join (Root, "server.key"), "-----BEGIN KEY-----" & ASCII.LF & "text" & ASCII.LF);
      Load := Files_Suite.Listings.Load_Directory_Generating_Thumbnails (Root, Files.Settings.Default_Settings);
      Assert (Item_Named ("big.nef").Thumbnail_Available, "a raw photo has a thumbnail");
      Assert (Item_Named ("plain.psd").Thumbnail_Available, "so has a drawing");
      Assert (Item_Named ("comic.cbz").Thumbnail_Available, "and a comic book");
      Assert (Files.Quick_Look.Preparation.Prepare (Item_Named ("big.nef")).Embedded, "a raw photo's is a preview");
      declare
         Content : constant Files.Quick_Look.Quick_Look_Content :=
           Files.Quick_Look.Preparation.Prepare (Item_Named ("plain.psd"));
      begin
         Assert (Content.Kind = Files.Quick_Look.Image_Content and then not Content.Embedded,
                 "a drawing's is the picture itself");
      end;
      Assert (Files.Quick_Look.Preparation.Prepare (Item_Named ("server.key")).Kind = Files.Quick_Look.Text_Content,
              "a certificate's key is a text, no presentation");
   end Test_Pictures_Laid_Out;
