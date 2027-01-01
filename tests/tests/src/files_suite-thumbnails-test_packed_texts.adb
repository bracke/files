with Ada.Streams;
with Files.File_System.Readable_Text;
with Files.File_System_Types;
with Files.Model.Filtering;
with Files.Model.Printing;
with Files.Model.Quick_Look;
with Files.Operations.Archives.Listing;
with Files.Quick_Look.Preparation;
with Files.UI_Types;
with Files_Suite.Interaction_Support;
with Guikit.Text_Lines;
with Tarlib.Errors;
with Tarlib.Files;
with Tarlib.Writers;
separate (Files_Suite.Thumbnails)
   --  What Quick Look reads of a file that holds its text packed: a book's
   --  chapters in their order, a document's paragraphs, slides and tables,
   --  an archive's names; and how a preview goes from a book's cover to its
   --  text and back.
   procedure Test_Packed_Texts (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.File_System_Types.Held_Text;
      use type Files.Quick_Look.Content_Kind;
      use type Zlib.Status_Code;
      package Readable_Text renames Files.File_System.Readable_Text;
      package Quick_Look renames Files.Model.Quick_Look;

      Eol : constant Character := ASCII.LF;

      type Part is record
         Name, Holds : Unbounded_String;
      end record;
      type Part_List is array (Positive range <>) of Part;

      function "+" (Text : String) return Unbounded_String renames To_Unbounded_String;

      procedure Write_Package (Name : String; Parts : Part_List) is
         Inputs : Zlib.Text_Array (Parts'Range);
         Names  : Zlib.Text_Array (Parts'Range);
         Status : Zlib.Status_Code;
      begin
         for Index in Parts'Range loop
            Inputs (Index) := +Join (Root, "parts/" & Character'Val (96 + Index));
            Names (Index) := Parts (Index).Name;
            Write_Binary_File (To_String (Inputs (Index)), To_String (Parts (Index).Holds));
         end loop;
         Zlib.ZIP_Files (Inputs, Join (Root, Name), Names, Status => Status);
         Assert (Status = Zlib.Ok, Name & " is written");
      end Write_Package;

      function Text_Of (Lines : Guikit.Text_Lines.List) return String is
         Text : Unbounded_String;
      begin
         for Index in 1 .. Lines.Length loop
            Append (Text, To_String (Lines (Index)) & Eol);
         end loop;
         return To_String (Text);
      end Text_Of;

      procedure Assert_Text (Name, Expected : String) is
         Read : constant Readable_Text.Text_Read := Readable_Text.Read (Join (Root, Name));
      begin
         Files_Suite.Support.Assert_Equal (Text_Of (Read.Lines), Expected, "the text of " & Name);
         Assert (not Read.Truncated, Name & " is read whole");
      end Assert_Text;

      procedure Assert_Listed (Name, Expected : String; Entries : Natural) is
         Read : constant Readable_Text.Text_Read := Files.Operations.Archives.Listing.Read (Join (Root, Name));
      begin
         Files_Suite.Support.Assert_Equal (Text_Of (Read.Lines), Expected, "what " & Name & " holds");
         Assert (Read.Entries = Entries, Name & " has" & Entries'Image & " entries, not" & Read.Entries'Image);
      end Assert_Listed;

      Bullet   : constant String := Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#A2#);
      Dash     : constant String := Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#94#);
      E_Acute  : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);

      Book_Lines : constant String :=
        "One" & Eol & Eol & "First & caf" & E_Acute & " " & Dash & " text" & Eol & Eol
        & Bullet & " a" & Eol & Bullet & " b" & Eol & Eol & "x | y" & Eol & Eol & "Two" & Eol & Eol & "Three" & Eol;

      --  A book in Folder: the second chapter's page is stored first.
      function Book (Folder : String) return Part_List is
        ([(+(Folder & "META-INF/container.xml"),
           +("<container><rootfiles><rootfile full-path=""OEBPS/book.opf""/></rootfiles></container>")),
          (+(Folder & "OEBPS/book.opf"),
           +("<opf:package><opf:manifest><opf:item id=""c2"" href=""two.xhtml""/>"
             & "<opf:item id=""nav"" href=""nav.xhtml"" properties=""nav""/>"
             & "<opf:item id=""pic"" href=""../cover.png"" properties=""cover-image""/>"
             & "<opf:item id=""c1"" href=""text/one%20page.xhtml""/></opf:manifest>"
             & "<opf:spine><opf:itemref idref=""nav""/><opf:itemref idref=""c1""/><opf:itemref idref=""c2""/>"
             & "</opf:spine></opf:package>")),
          (+(Folder & "OEBPS/two.xhtml"), +"<html><body><p>Two</p><p>&#160;</p><p>Three</p></body></html>"),
          (+(Folder & "OEBPS/nav.xhtml"), +"<html><body><p>Contents</p></body></html>"),
          (+(Folder & "OEBPS/text/one page.xhtml"),
           +("<?xml version=""1.0""?><!DOCTYPE html><html><head><title>No</title><style>p {}</style></head><body>"
             & Eol & "<h1>One</h1>" & Eol & "<!-- <p>no</p> --><p>First &amp; <b>caf</b>&eacute;" & Eol
             & "   &mdash; te&shy;xt</p><ul><li>a</li><li><p>b</p></li></ul>"
             & "<table><tr><td>x</td><td>y</td></tr></table><script>no</script></body></html>")),
          (+(Folder & "cover.png"),
           +Files_Suite.Support.Images.Minimal_Png_RGB (1, 1, ASCII.NUL & "abc"))]);

      procedure Check (Result : Tarlib.Errors.Status) is
      begin
         Assert (Tarlib.Errors.Is_Success (Result), "the test tar is written: " & Result.Code'Image);
      end Check;

      procedure Write_Tar (Name : String) is
         Output : aliased Tarlib.Files.File_Output_Sink;
         Tar    : Tarlib.Writers.Writer;
         Result : Tarlib.Errors.Status;
         Data   : constant Ada.Streams.Stream_Element_Array (1 .. 1_500) := [others => 65];
      begin
         Tarlib.Files.Create_Write (Output, Join (Root, Name), Result);
         Check (Result);
         Tar.Initialize (Output, Result);
         Check (Result);
         for Entry_Name of Zlib.Text_Array'[+"docs/b.txt", +"a.txt"] loop
            Tar.Begin_File (To_String (Entry_Name), Data'Length, Result);
            Check (Result);
            Tar.Write (Data, Result);
            Check (Result);
            Tar.End_Entry (Result);
            Check (Result);
         end loop;
         Tar.Finish (Result);
         Check (Result);
         Tarlib.Files.Close (Output, Result);
         Check (Result);
      end Write_Tar;

      Status : Zlib.Status_Code;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Join (Root, "parts"));
      Write_Package ("book.epub", Book (""));
      Assert_Text ("book.epub", Book_Lines);
      Write_Package ("folder.epub", Book ("A Book.epub/"));
      Assert_Text ("folder.epub", Book_Lines);
      Zlib.ZIP_Files
        ([+Join (Root, "folder.epub")], Join (Root, "packed.epub"), [+"folder.epub"], Status => Status);
      Assert (Status = Zlib.Ok, "a book is packed once more");
      Assert_Text ("packed.epub", Book_Lines);
      --  A chapter that is encrypted is no text.
      Write_Package
        ("bought.epub",
         [Book ("") (1), Book ("") (2), (+"OEBPS/two.xhtml", +(Character'Val (200) & "x<p>garbled</p>"))]);
      Assert_Text ("bought.epub", "");

      Write_Package
        ("letter.odt",
         [(+"mimetype", +"application/vnd.oasis.opendocument.text"),
          (+"content.xml",
           +("<office:document-content><office:styles><text:p>no</text:p></office:styles><office:body><office:text>"
             & "<text:h>Title</text:h><text:p>a<text:s text:c=""2""/>b<text:tab/>c<text:line-break/>d</text:p>"
             & "<text:p/><text:p>e<office:annotation><text:p>no</text:p></office:annotation></text:p>"
             & "<table:table table:name=""T""><table:table-row><table:table-cell><text:p>x</text:p><text:p>y</text:p>"
             & "</table:table-cell><table:table-cell><text:p>z</text:p></table:table-cell></table:table-row>"
             & "</table:table></office:text></office:body></office:document-content>"))]);
      Assert_Text
        ("letter.odt",
         "Title" & Eol & Eol & "a  b    c" & Eol & "d" & Eol & Eol & "e" & Eol & Eol & "x y | z" & Eol);

      Write_Package
        ("sheet.ods",
         [(+"mimetype", +"application/vnd.oasis.opendocument.spreadsheet"),
          (+"content.xml",
           +("<office:body><office:spreadsheet><table:table table:name=""Costs &amp; more""><table:table-row>"
             & "<table:table-cell><text:p>a</text:p></table:table-cell>"
             & "<table:table-cell table:number-columns-repeated=""2""/><table:table-cell><text:p>4</text:p>"
             & "</table:table-cell><table:table-cell table:number-columns-repeated=""1000""/></table:table-row>"
             & "</table:table></office:spreadsheet></office:body>"))]);
      Assert_Text ("sheet.ods", "Costs & more" & Eol & Eol & "a |  |  | 4" & Eol);

      Write_Package
        ("letter.docx",
         [(+"word/document.xml",
           +("<w:document><w:body><w:p><w:r><w:t>One</w:t></w:r><w:r><w:tab/><w:t xml:space=""preserve""> two</w:t>"
             & "</w:r></w:p><w:p/><w:p><w:r><w:t>Three</w:t><w:instrText>PAGE</w:instrText></w:r></w:p>"
             & "<mc:AlternateContent><mc:Fallback><w:p><w:r><w:t>no</w:t></w:r></w:p></mc:Fallback>"
             & "</mc:AlternateContent><w:tbl><w:tr><w:tc><w:p><w:r><w:t>x</w:t></w:r></w:p></w:tc>"
             & "<w:tc><w:p><w:r><w:t>y</w:t></w:r></w:p></w:tc></w:tr></w:tbl></w:body></w:document>"))]);
      Assert_Text ("letter.docx", "One     two" & Eol & Eol & "Three" & Eol & Eol & "x | y" & Eol);

      Write_Package
        ("talk.pptx",
         [(+"ppt/presentation.xml",
           +"<p:presentation><p:sldIdLst><p:sldId r:id=""r2""/><p:sldId r:id=""r1""/></p:sldIdLst></p:presentation>"),
          (+"ppt/_rels/presentation.xml.rels",
           +("<Relationships><Relationship Id=""r1"" Target=""slides/slide1.xml""/>"
             & "<Relationship Target=""/ppt/slides/slide2.xml"" Id=""r2""/></Relationships>")),
          (+"ppt/slides/slide1.xml", +"<p:sld><a:p><a:r><a:t>Last</a:t></a:r></a:p></p:sld>"),
          (+"ppt/slides/slide2.xml",
           +"<p:sld><a:p><a:r><a:t>First</a:t></a:r></a:p><a:p><a:r><a:t>line</a:t></a:r></a:p></p:sld>")]);
      Assert_Text ("talk.pptx", "First" & Eol & "line" & Eol & Eol & "Last" & Eol);

      Write_Package
        ("sheet.xlsx",
         [(+"xl/workbook.xml", +"<workbook><sheets><sheet name=""One"" r:id=""r1""/></sheets></workbook>"),
          (+"xl/_rels/workbook.xml.rels",
           +"<Relationships><Relationship Id=""r1"" Target=""worksheets/sheet1.xml""/></Relationships>"),
          (+"xl/sharedStrings.xml",
           +("<sst><si><t>a</t></si><si><r>"
             & "<t>b</t></r><r><t>c</t></r><rPh><t>no</t></rPh></si></sst>")),
          (+"xl/styles.xml",
           +("<styleSheet><numFmts><numFmt numFmtId=""170"" formatCode=""&quot;d&quot;0.0""/>"
             & "<numFmt numFmtId=""171"" formatCode=""yyyy""/></numFmts><cellStyleXfs><xf numFmtId=""14""/>"
             & "</cellStyleXfs><cellXfs><xf numFmtId=""0""/><xf numFmtId=""14""/><xf numFmtId=""170""/>"
             & "<xf numFmtId=""171""/></cellXfs></styleSheet>")),
          (+"xl/worksheets/sheet1.xml",
           +("<worksheet><sheetData><row><c r=""A1"" t=""s""><v>1</v></c><c r=""C1"" t=""s""><v>0</v></c></row>"
             & "<row><c r=""A2""><v>0.30000000000000004</v></c><c r=""B2"" s=""1""><v>45292</v></c>"
             & "<c r=""C2"" s=""3""><v>45351.5</v></c><c r=""D2"" s=""2""><v>12.50</v></c>"
             & "<c r=""E2"" s=""1""/><c r=""F2"" t=""inlineStr""><is><t>in</t></is></c></row>"
             & "</sheetData></worksheet>"))]);
      Assert_Text
        ("sheet.xlsx",
         "One" & Eol & Eol & "bc |  | a" & Eol & "0.3 | 2024-01-01 | 2024-02-29 12:00 | 12.5 |  | in" & Eol);

      Write_Binary_File (Join (Root, "broken.docx"), "no archive");
      Assert_Text ("broken.docx", "");

      --  Archives.
      Write_Package ("some.zip", [(+"b.txt", +"12"), (+"a/c.txt", +[1 .. 1_600 => 'x'])]);
      Assert_Listed
        ("some.zip", "         a/" & Eol & "   2 kB    c.txt" & Eol & "    2 B  b.txt" & Eol, 2);
      Write_Tar ("some.tar");
      declare
         Listed : constant String := "   2 kB  a.txt" & Eol & "         docs/" & Eol & "   2 kB    b.txt" & Eol;
      begin
         Assert_Listed ("some.tar", Listed, 2);
         Zlib.GZip_File (Join (Root, "some.tar"), Join (Root, "some.tar.gz"), Status => Status);
         Assert (Status = Zlib.Ok, "a tar is compressed with gzip");
         Assert_Listed ("some.tar.gz", Listed, 2);
         Ada.Directories.Copy_File (Join (Root, "some.tar.gz"), Join (Root, "other.tgz"));
         Assert_Listed ("other.tgz", Listed, 2);
         Zlib.Zstd_File (Join (Root, "some.tar"), Join (Root, "some.tar.zst"), Natural'Last, Status);
         Assert (Status = Zlib.Ok, "and with Zstandard");
         Assert_Listed ("some.tar.zst", Listed, 2);
         Zlib.Compress_File
           (Zlib.XZ_Stream, Join (Root, "some.tar"), Join (Root, "some.tar.xz"), Interfaces.Unsigned_64'Last, Status);
         Assert (Status = Zlib.Ok, "with XZ");
         Assert_Listed ("some.tar.xz", Listed, 2);
         Zlib.Compress_File
           (Zlib.BZip2_Stream, Join (Root, "some.tar"), Join (Root, "some.tbz2"), Interfaces.Unsigned_64'Last, Status);
         Assert (Status = Zlib.Ok, "and with bzip2");
         Assert_Listed ("some.tbz2", Listed, 2);
      end;
      Write_Binary_File (Join (Root, "broken.tar.gz"), "no archive");
      Assert_Listed ("broken.tar.gz", "", 0);
      Write_Binary_File (Join (Root, "broken.tar.xz"), "no archive");
      Assert_Listed ("broken.tar.xz", "", 0);

      --  Which files are read for it.
      declare
         function Kind (Name : String; Filetype : String := "") return Files.File_System_Types.Held_Text is
           (Readable_Text.Kind_Of (Files.Types.Regular_File_Item, Filetype, Name));
      begin
         Assert (Kind ("a.EPUB") = Files.File_System_Types.Book_Text, "a book");
         Assert (Kind ("a.ott") = Files.File_System_Types.Document_Text, "a template");
         Assert (Kind ("a.tar.gz") = Files.File_System_Types.Archive_Listing, "a compressed tar");
         Assert (Kind ("a.txt.gz") = Files.File_System_Types.No_Text, "a compressed text is no archive");
         Assert (Kind ("a.tar.bz2") = Files.File_System_Types.Archive_Listing
                 and then Kind ("a.txz") = Files.File_System_Types.Archive_Listing
                 and then Kind ("a.txt.xz") = Files.File_System_Types.No_Text, "by any packing");
         Assert (Kind ("a", "application/zip") = Files.File_System_Types.Archive_Listing, "by its type alone");
         Assert (Kind ("a.txt") = Files.File_System_Types.No_Text, "a text is shown anyway");
         Assert
           (Readable_Text.Kind_Of (Files.Types.Directory_Item, "", "a.zip") = Files.File_System_Types.No_Text,
            "a folder is no archive");
      end;

      --  The preview: a cover, then the text, and back.
      declare
         Model : Files.Model.Window_Model := Files_Suite.Interaction_Support.Loaded_Model (Root);

         function Shown return Files.Quick_Look.Content_Kind is (Quick_Look.Content_Of (Model).Kind);

         procedure Open (Name : String) is
         begin
            Files_Suite.Support.Models.Select_Name (Model, Name);
            Quick_Look.Open
              (Model, Files.Quick_Look.Preparation.Prepare (Files.Model.Selection.Selected_Item (Model)));
         end Open;

         procedure Give (Name : String) is
            Read : constant Readable_Text.Text_Read :=
              (if Quick_Look.Content_Of (Model).Holds = Files.File_System_Types.Archive_Listing
               then Files.Operations.Archives.Listing.Read (Join (Root, Name))
               else Readable_Text.Read (Join (Root, Name)));
         begin
            Quick_Look.Set_Held_Text (Model, Join (Root, Name), Read.Lines, Read.Truncated, Read.Entries);
         end Give;
      begin
         Open ("book.epub");
         Assert (Quick_Look.Wants_Held_Text (Model), "a book's text is asked for");
         Assert (not Quick_Look.Can_Turn (Model, Forward => True), "there is none to turn to yet");
         Give ("letter.docx");
         Assert (Quick_Look.Wants_Held_Text (Model), "another file's is not taken");
         Give ("book.epub");
         Assert (not Quick_Look.Wants_Held_Text (Model), "it is read once");
         Assert (Shown = Files.Quick_Look.Image_Content, "the cover stays");
         Assert (Quick_Look.Scrolls (Model), "Page Down goes on from it");
         Quick_Look.Turn_Page (Model, Forward => True);
         Assert (Shown = Files.Quick_Look.Text_Content, "to the text");
         Assert (not Quick_Look.Can_Turn (Model, Forward => True) and then Quick_Look.Can_Turn (Model, False),
                 "after which there is the cover alone");
         Assert (not Files.Model.Printing.Can_Print (Model), "a packed text is not printed as the file");
         Assert (not Quick_Look.Wants_Line_Count (Model), "nor are its lines counted in the file");
         Quick_Look.Scroll (Model, -1);
         Assert (Shown = Files.Quick_Look.Image_Content, "the wheel goes back to the cover");
         Quick_Look.Scroll (Model, 3);
         Assert (Shown = Files.Quick_Look.Text_Content and then Quick_Look.Scroll_Lines (Model) = 0,
                 "and on to the text's start");
         Quick_Look.Scroll (Model, 2);
         Quick_Look.Scroll (Model, -1);
         Assert (Shown = Files.Quick_Look.Text_Content and then Quick_Look.Scroll_Lines (Model) = 1,
                 "in the text it scrolls");
         Quick_Look.Scroll_Page (Model, Quick_Look.To_Top);
         Quick_Look.Scroll_Page (Model, Quick_Look.Page_Up);
         Assert (Shown = Files.Quick_Look.Image_Content, "Page Up at its start shows the cover");
         Quick_Look.Set_No_Picture (Model, Join (Root, "book.epub"));
         Assert (Shown = Files.Quick_Look.Text_Content, "a book whose cover cannot be read shows its text");

         Open ("bought.epub");
         Give ("bought.epub");
         Quick_Look.Turn_Page (Model, Forward => True);
         Assert (Shown = Files.Quick_Look.Image_Content, "an encrypted book has its cover alone");

         Open ("letter.docx");
         Give ("letter.docx");
         Assert (Shown = Files.Quick_Look.Text_Content, "a document shows its text");

         Open ("some.zip");
         Assert (Shown = Files.Quick_Look.Info_Content, "an archive is described until it is read");
         Give ("some.zip");
         Assert (Shown = Files.Quick_Look.Text_Content and then Quick_Look.Content_Of (Model).Entry_Count = 2,
                 "and then shows what it holds");
      end;

      --  A search of the files' text looks into them, and a preview then opens
      --  where the words are.
      declare
         Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
         Model    : Files.Model.Window_Model;
         Window   : Files.Model.Window_Model;

         procedure Search (Words : String) is
         begin
            Files_Suite.Support.Models.Open_Folder (Model, Root, Settings);
            Files_Suite.Operations_Support.Search_In_Background
              (Model, Settings, Words, Files.UI_Types.Search_Contents);
         end Search;
      begin
         Search ("2024-02-29");
         Files_Suite.Support.Assert_Equal (Files.Model.Item_Count (Model), 1, "a sheet has the date");
         Search ("""First & caf""");
         Files_Suite.Support.Assert_Equal (Files.Model.Item_Count (Model), 3, "every copy of the book has the words");
         for Item of Files.Model.Filtering.Results (Model) loop
            Assert (Item.Found.Number > 0 and then Item.Found.Unnumbered, "found in a text without line numbers");
         end loop;
         Files_Suite.Support.Models.Select_Name (Model, "book.epub");
         Quick_Look.Open
           (Model, Files.Quick_Look.Preparation.Prepare (Files.Model.Selection.Selected_Item (Model)));
         Quick_Look.Detach (Model, Window);
         declare
            Read : constant Readable_Text.Text_Read := Readable_Text.Read (Join (Root, "book.epub"));
         begin
            Quick_Look.Set_Held_Text (Window, Join (Root, "book.epub"), Read.Lines, Read.Truncated, Read.Entries);
         end;
         Assert (Quick_Look.Content_Of (Window).Kind = Files.Quick_Look.Text_Content,
                 "the preview goes past the cover to what was found");
         Assert (Quick_Look.Current_Match (Window) > 0, "which is marked");
      end;
   end Test_Packed_Texts;
