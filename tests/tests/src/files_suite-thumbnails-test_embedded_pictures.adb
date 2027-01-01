with Ada.Unchecked_Deallocation;
with Files.File_System.Embedded_Pictures;
with Files.Images;
with Files.Quick_Look.Preparation;
with Files.Model.Quick_Look;
with Files_Suite.Interaction_Support;
with Files_Suite.Listings;
separate (Files_Suite.Thumbnails)
   --  Music files, e-books, drawings and models have the picture they hold as
   --  their thumbnail, and Quick Look shows it; one without a picture keeps
   --  its icon, and Quick Look what is known of the file.
   procedure Test_Embedded_Pictures (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Quick_Look.Content_Kind;
      use type Zlib.Status_Code;

      function Pixels_Of (Red, Green, Blue : Natural) return String is
        (Files_Suite.Support.Images.Minimal_Png_RGB
           (1, 1, ASCII.NUL & Character'Val (Red) & Character'Val (Green) & Character'Val (Blue)));

      Red_Png   : constant String := Pixels_Of (255, 0, 0);
      Green_Png : constant String := Pixels_Of (0, 255, 0);
      Settings  : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Load      : Files.File_System.Directory_Load_Result;

      --  Archive Name of the entries A to D, with their contents.
      procedure Write_Archive (Name, A, A_Holds, B, B_Holds : String; C, C_Holds, D, D_Holds : String := "") is
         Count  : constant Positive := (if C = "" then 2 elsif D = "" then 3 else 4);
         Inputs : Zlib.Text_Array (1 .. Count);
         Names  : Zlib.Text_Array (1 .. Count);
         Status : Zlib.Status_Code;

         procedure Add (Index : Positive; Entry_Name, Holds : String) is
            Part : constant String := Join (Root, "parts/" & Character'Val (96 + Index));
         begin
            Write_Binary_File (Part, Holds);
            Inputs (Index) := To_Unbounded_String (Part);
            Names (Index) := To_Unbounded_String (Entry_Name);
         end Add;
      begin
         Add (1, A, A_Holds);
         Add (2, B, B_Holds);
         if C /= "" then
            Add (3, C, C_Holds);
         end if;
         if D /= "" then
            Add (4, D, D_Holds);
         end if;
         Zlib.ZIP_Files (Inputs, Join (Root, Name), Names, Status => Status);
         Assert (Status = Zlib.Ok, Name & " is written");
      end Write_Archive;

      --  Archive Name of the file Holds, as the only entry.
      procedure Write_Packed (Name, Holds : String) is
         Status : Zlib.Status_Code;
      begin
         Zlib.ZIP_Files
           ([To_Unbounded_String (Join (Root, Holds))], Join (Root, Name), [To_Unbounded_String (Holds)],
            Status => Status);
         Assert (Status = Zlib.Ok, Name & " is written");
      end Write_Packed;

      --  An MP3 file's ID3v2.3 tag with a front cover, no sound after it.
      function With_Cover (Picture : String) return String is
         Payload : constant String :=
           ASCII.NUL & "image/png" & ASCII.NUL & Character'Val (3) & ASCII.NUL & Picture;
         Frame   : constant String :=
           "APIC" & Files_Suite.Support.Images.Be32 (Interfaces.Unsigned_32 (Payload'Length))
           & ASCII.NUL & ASCII.NUL & Payload;
         Size    : constant Natural := Frame'Length;
      begin
         return "ID3" & Character'Val (3) & ASCII.NUL & ASCII.NUL
           & Character'Val (Size / 128 ** 3) & Character'Val (Size / 128 ** 2 mod 128)
           & Character'Val (Size / 128 mod 128) & Character'Val (Size mod 128) & Frame;
      end With_Cover;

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

      --  The thumbnail is one colour: red, or green.
      procedure Assert_Thumbnail (Name : String; Red : Boolean) is
         Item : constant Files.Items.Directory_Item := Item_Named (Name);
      begin
         Assert
           (Item.Thumbnail_Available,
            Name & " has its picture as its thumbnail; read again it has one: "
            & Files.File_System.Embedded_Pictures.Decode (Join (Root, Name), 64).Available'Image);
         Assert
           ((Item.Thumbnail_Pixels.Element (1) = 255) = Red and then (Item.Thumbnail_Pixels.Element (2) = 255) /= Red,
            Name & " shows the picture meant");
      end Assert_Thumbnail;

      Container : constant String :=
        "<?xml version=""1.0""?><container><rootfiles><rootfile media-type=""x"" full-path=""OEBPS/book.opf""/>"
        & "</rootfiles></container>";
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Join (Root, "parts"));
      Write_Binary_File (Join (Root, "song.mp3"), With_Cover (Red_Png));
      Write_Binary_File (Join (Root, "track"), With_Cover (Red_Png));
      Write_Binary_File (Join (Root, "silent.mp3"), "ID3" & Character'Val (3) & [1 .. 7 => ASCII.NUL]);
      Write_Archive ("model.3mf", "3D/3dmodel.model", "x", "Metadata/thumbnail.png", Red_Png);
      Write_Archive ("part.FCStd", "Document.xml", "x", "thumbnails/Thumbnail.png", Red_Png);
      --  The small preview serves a thumbnail, the finished picture Quick Look.
      Write_Archive ("art.kra", "mergedimage.png", Green_Png, "preview.png", Red_Png);
      Write_Archive
        ("new.epub", "META-INF/container.xml", Container, "OEBPS/book.opf",
         "<package><manifest><item id=""a"" href=""a.png""/>"
         & "<opf:item properties=""x cover-image"" href=""../art/the%20cover.png""/></manifest></package>",
         "art/the cover.png", Red_Png);
      Write_Archive
        ("old.epub", "META-INF/container.xml", Container, "OEBPS/book.opf",
         "<package><metadata><meta content=""pic"" name=""cover""/></metadata>"
         & "<manifest><item href='c.png' id='pic'/></manifest></package>",
         "OEBPS/c.png", Red_Png);
      --  Packed with the folder it was unpacked in, its cover named as any picture.
      Write_Archive
        ("folder.epub", "A Book.epub/META-INF/container.xml", Container, "A Book.epub/OEBPS/book.opf",
         "<package><metadata><meta name=""cover"" content=""p7""/></metadata>"
         & "<manifest><item id=""p1"" href=""1.png""/><item id=""p7"" href=""pictures/7.png""/></manifest></package>",
         "A Book.epub/OEBPS/pictures/7.png", Red_Png, "A Book.epub/OEBPS/1.png", Green_Png);
      --  No cover but the page the guide calls one.
      Write_Archive
        ("page.epub", "A Book.epub/META-INF/container.xml", Container, "A Book.epub/OEBPS/book.opf",
         "<package><guide><reference type=""cover"" href=""text/first.xhtml#top""/></guide></package>",
         "A Book.epub/OEBPS/text/first.xhtml", "<html><svg:svg><svg:image xlink:href=""../7.png""/></svg:svg></html>",
         "A Book.epub/OEBPS/7.png", Red_Png);
      --  Bought from Apple: its cover cannot be read, the one beside it can.
      Write_Archive
        ("bought.epub", "A Book.epub/META-INF/container.xml", Container, "A Book.epub/OEBPS/book.opf",
         "<package><manifest><item properties=""cover-image"" href=""7.jpg""/></manifest></package>",
         "A Book.epub/OEBPS/7.jpg", "encrypted", "A Book.epub/iTunesArtwork", Red_Png);
      --  A book packed once more, and one more often than is looked into.
      Write_Packed ("packed.epub", "folder.epub");
      Write_Packed ("deeper.epub", "packed.epub");
      --  Two books in one archive: neither is the file's.
      Write_Archive
        ("two.epub", "A/META-INF/container.xml", Container, "B/META-INF/container.xml", Container,
         "A/OEBPS/book.opf",
         "<package><manifest><item properties=""cover-image"" href=""7.png""/></manifest></package>",
         "A/OEBPS/7.png", Red_Png);
      --  A picture's file larger than a listing task's stack.
      declare
         type String_Access is access String;
         procedure Release is new Ada.Unchecked_Deallocation (String, String_Access);
         Large : String_Access := new String (1 .. 20 * 1024 * 1024);
      begin
         Large.all := [others => ASCII.NUL];
         Large (1 .. Red_Png'Length) := Red_Png;
         Write_Binary_File (Join (Root, "large.png"), Large.all);
         Release (Large);
      end;
      Write_Archive ("bare.epub", "META-INF/container.xml", "<container/>", "a.png", Red_Png);
      Write_Binary_File (Join (Root, "broken.epub"), "no archive");
      --  Read as an image it would be one: nothing reads such sound for a cover.
      Write_Binary_File (Join (Root, "sound.wav"), Red_Png);

      --  Why a picture is missed is said on standard error: on a host that
      --  cannot be debugged directly it once was, for a book alone.
      Ada.Environment_Variables.Set ("FILES_DIAGNOSTICS", "1");
      begin
         Load := Files_Suite.Listings.Load_Directory_Generating_Thumbnails (Root, Settings);
      exception
         when others =>
            Ada.Environment_Variables.Clear ("FILES_DIAGNOSTICS");
            raise;
      end;
      Ada.Environment_Variables.Clear ("FILES_DIAGNOSTICS");
      Assert_Thumbnail ("song.mp3", Red => True);
      Assert_Thumbnail ("track", Red => True);
      Assert_Thumbnail ("model.3mf", Red => True);
      Assert_Thumbnail ("part.FCStd", Red => True);
      Assert_Thumbnail ("art.kra", Red => True);
      Assert_Thumbnail ("new.epub", Red => True);
      Assert_Thumbnail ("old.epub", Red => True);
      Assert_Thumbnail ("large.png", Red => True);
      Assert_Thumbnail ("folder.epub", Red => True);
      Assert_Thumbnail ("page.epub", Red => True);
      Assert_Thumbnail ("bought.epub", Red => True);
      Assert_Thumbnail ("packed.epub", Red => True);
      Assert (not Item_Named ("deeper.epub").Thumbnail_Available, "no book is unpacked from a packed one");
      Assert (not Item_Named ("two.epub").Thumbnail_Available, "an archive of two books has neither's cover");
      Assert (not Item_Named ("silent.mp3").Thumbnail_Available, "music without a cover keeps its icon");
      Assert (not Item_Named ("bare.epub").Thumbnail_Available, "so does a book that names none");
      Assert (not Item_Named ("broken.epub").Thumbnail_Available, "and one that is no archive");
      Assert (not Item_Named ("sound.wav").Thumbnail_Available, "sound no cover is read from is not read at all");

      declare
         Large : constant Files.Images.Decoded_Image :=
           Files.File_System.Embedded_Pictures.Decode (Join (Root, "art.kra"), Files.Quick_Look.Preview_Side);
      begin
         Assert (Large.Available and then Large.Pixels.Element (Large.Pixels.First_Index + 1) = 255,
                 "a drawing is previewed by its finished picture");
      end;

      declare
         procedure Assert_Previewed (Name : String) is
            Content : constant Files.Quick_Look.Quick_Look_Content :=
              Files.Quick_Look.Preparation.Prepare (Item_Named (Name));
         begin
            Assert (Content.Kind = Files.Quick_Look.Image_Content and then Content.Embedded,
                    Name & " is previewed by its picture");
         end Assert_Previewed;
      begin
         Assert_Previewed ("song.mp3");
         Assert_Previewed ("track");
         Assert_Previewed ("new.epub");
         Assert_Previewed ("folder.epub");
         Assert_Previewed ("page.epub");
         Assert_Previewed ("bought.epub");
         Assert_Previewed ("packed.epub");
      end;

      --  A file without one: what is known of it, once the picture is missed.
      declare
         Model : Files.Model.Window_Model := Files_Suite.Interaction_Support.Loaded_Model (Root);
      begin
         Files_Suite.Support.Models.Select_Name (Model, "silent.mp3");
         Files.Model.Quick_Look.Open
           (Model, Files.Quick_Look.Preparation.Prepare (Files.Model.Selection.Selected_Item (Model)));
         Files.Model.Quick_Look.Set_No_Picture (Model, Join (Root, "song.mp3"));
         Assert (Files.Model.Quick_Look.Content_Of (Model).Kind = Files.Quick_Look.Image_Content,
                 "an answer for another file changes nothing");
         Files.Model.Quick_Look.Set_No_Picture (Model, Join (Root, "silent.mp3"));
         Assert (Files.Model.Quick_Look.Content_Of (Model).Kind = Files.Quick_Look.Info_Content,
                 "music without a cover shows what is known of the file");
      end;
   end Test_Embedded_Pictures;
