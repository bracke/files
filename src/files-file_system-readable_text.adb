with Ada.Containers.Indefinite_Hashed_Maps;
with Ada.Long_Float_Text_IO;
with Ada.Streams.Stream_IO;
with Ada.Strings.Fixed;
with Ada.Strings.Hash;
with Ada.Strings.Unbounded;
with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;
with Ada.Unchecked_Deallocation;
with Files.Diagnostics;
with Files.File_System.Zip_Packages;
with Files.File_Types;
with Files.Name_Parts;
with Files.Text_Basics;
with Files.Text_Case;
with Hostkit.Fs;

package body Files.File_System.Readable_Text is
   use Ada.Strings.Fixed;
   use Ada.Strings.Unbounded;
   use Files.Text_Basics;
   use type Files.Types.Item_Kind;

   --  Larger is no chapter, nor a document anyone reads in a preview.
   Max_Entry_Bytes   : constant := 64 * 1024 * 1024;
   Max_Package_Bytes : constant := 2 * 1024 * 1024;

   --  What stands between two cells of a table's row.
   Cell_Separator : constant String := " | ";

   function Kind_Of
     (Kind     : Files.Types.Item_Kind;
      Filetype : String;
      Name     : String)
      return Files.File_System_Types.Held_Text
   is
      Extension : constant String := Files.File_Types.Normalized_Extension_Of (Name);
      Mime      : constant String := (if Extension = "" then Files.Text_Case.To_Lower_Ascii (Filetype) else "");
   begin
      if Kind /= Files.Types.Regular_File_Item then
         return No_Text;
      elsif Extension = "epub" or else Mime = "application/epub+zip" then
         return Book_Text;
      elsif Extension in "odt" | "ods" | "odp" | "odg" | "ott" | "ots" | "otp" | "otg"
                     | "docx" | "docm" | "dotx" | "dotm" | "xlsx" | "xlsm" | "xltx" | "xltm"
                     | "pptx" | "pptm" | "potx" | "potm" | "ppsx" | "ppsm"
        or else Starts_With (Mime, "application/vnd.oasis.opendocument.")
        or else Starts_With (Mime, "application/vnd.openxmlformats-officedocument.")
      then
         return Document_Text;
      elsif Extension in "zip" | "7z" | "zst" | "tzst" | "tar" | "tgz" | "tbz2" | "tbz" | "txz" | "rar" | "iso" | "cpio"
                     | "jar" | "war" | "apk" | "xpi" | "whl"
        or else (Extension in "gz" | "bz2" | "xz"
                 and then Files.File_Types.Normalized_Extension_Of (Files.Name_Parts.Stem_Of (Name)) = "tar")
        or else Mime in "application/zip" | "application/x-7z-compressed" | "application/x-tar"
      then
         return Archive_Listing;
      end if;
      return No_Text;
   end Kind_Of;

   ----------------------------------------------------------------------
   --  Writing lines
   ----------------------------------------------------------------------

   --  A text being put together from a document's markup.
   --  @field Read What is done of it.
   --  @field Line The line being written.
   --  @field Space Whether a space comes before what is written next.
   --  @field Gap Whether an empty line does.
   --  @field Mark Whether a list item's mark does.
   --  @field Bytes How long it is.
   type Writer is limited record
      Read  : Text_Read;
      Line  : Files.Types.UString;
      Space : Boolean := False;
      Gap   : Boolean := False;
      Mark  : Boolean := False;
      Bytes : Natural := 0;
   end record;

   --  The most text read of one file.
   Max_Bytes : constant := 8 * 1024 * 1024;

   function Is_Full (To : Writer) return Boolean is (To.Bytes >= Max_Bytes);

   --  The mark before a list's item, in UTF-8.
   Bullet : constant String := Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#A2#);

   --  Add Text to the line, after the empty line, the mark and the space owed.
   procedure Put (To : in out Writer; Text : String) is
   begin
      if Text = "" then
         return;
      elsif Is_Full (To) then
         To.Read.Truncated := True;
         return;
      end if;
      if Length (To.Line) = 0 then
         if To.Gap and then not To.Read.Lines.Is_Empty then
            To.Read.Lines.Append (Null_Unbounded_String);
         end if;
         To.Gap := False;
         if To.Mark then
            Append (To.Line, Bullet & " ");
            To.Mark := False;
         end if;
      elsif To.Space and then Element (To.Line, Length (To.Line)) /= ' ' then
         Append (To.Line, ' ');
      end if;
      To.Space := False;
      Append (To.Line, Text);
      To.Bytes := To.Bytes + Text'Length;
   end Put;

   --  Add Text as a page shows it: blanks and line ends, however many, are a
   --  space, and none begins a line.
   procedure Put_Words (To : in out Writer; Text : String) is
      First : Natural := 0;

      --  Add a word, but no no-break space alone to an empty line: that is how
      --  a page leaves a line blank.
      procedure Add (Word : String) is
         Blank : constant String := Character'Val (16#C2#) & Character'Val (16#A0#);
      begin
         if Length (To.Line) > 0 or else Word /= Blank then
            Put (To, Word);
         end if;
      end Add;
   begin
      for Index in Text'Range loop
         if Text (Index) in ' ' | ASCII.HT | ASCII.LF | ASCII.CR then
            if First > 0 then
               Add (Text (First .. Index - 1));
               First := 0;
            end if;
            To.Space := True;
         elsif First = 0 then
            First := Index;
         end if;
      end loop;
      if First > 0 then
         Add (Text (First .. Text'Last));
      end if;
   end Put_Words;

   --  End the line, if anything is on it.
   procedure End_Line (To : in out Writer) is
   begin
      if Length (To.Line) > 0 then
         To.Read.Lines.Append (To.Line);
         To.Line := Null_Unbounded_String;
      end if;
      To.Space := False;
   end End_Line;

   --  End the line and leave an empty one before the next.
   procedure End_Paragraph (To : in out Writer) is
   begin
      End_Line (To);
      --  A list item's text may be a paragraph of its own.
      To.Gap := not To.Mark;
   end End_Paragraph;

   ----------------------------------------------------------------------
   --  Reading markup
   ----------------------------------------------------------------------

   --  Text with its entities as the characters they name.
   function Decoded (Text : String) return String is separate;

   --  An element's name without its prefix.
   function Local_Name (Tag : String) return String is
      First : Positive := Tag'First;
      Last  : Natural := Tag'First - 1;
   begin
      for Index in Tag'Range loop
         exit when Tag (Index) in ' ' | ASCII.HT | ASCII.LF | ASCII.CR | '/' | '>';
         if Tag (Index) = ':' then
            First := Index + 1;
         end if;
         Last := Index;
      end loop;
      return Tag (First .. Last);
   end Local_Name;

   --  Go through XML or a web page: On_Tag is called for each tag with its
   --  element's name, without the prefix, the tag itself, and whether it
   --  opens and closes the element, one that is empty doing both; On_Text
   --  for the text between two tags, its entities decoded. Comments and
   --  declarations are passed over. Ends early once Done says so.
   procedure Scan
     (Text    : String;
      On_Tag  : not null access procedure (Name, Tag : String; Opens, Closes : Boolean);
      On_Text : not null access procedure (Piece : String);
      Done    : not null access function return Boolean)
   is
      At_Pos : Positive := Text'First;

      --  Go on after the next Mark; at the end when there is none.
      procedure Pass (Mark : String) is
         Found : constant Natural := Index (Text, Mark, At_Pos);
      begin
         At_Pos := (if Found = 0 then Text'Last + 1 else Found + Mark'Length);
      end Pass;
   begin
      while At_Pos <= Text'Last and then not Done.all loop
         if Text (At_Pos) /= '<' then
            declare
               Next : constant Natural := Index (Text, "<", At_Pos);
               Last : constant Natural := (if Next = 0 then Text'Last else Next - 1);
            begin
               On_Text (Decoded (Text (At_Pos .. Last)));
               At_Pos := Last + 1;
            end;
         elsif Starts_With (Text (At_Pos .. Natural'Min (Text'Last, At_Pos + 3)), "<!--") then
            Pass ("-->");
         elsif Starts_With (Text (At_Pos .. Natural'Min (Text'Last, At_Pos + 8)), "<![CDATA[") then
            declare
               Start : constant Positive := At_Pos + 9;
               Stop  : constant Natural := Index (Text, "]]>", At_Pos);
            begin
               On_Text (Text (Start .. (if Stop = 0 then Text'Last else Stop - 1)));
               Pass ("]]>");
            end;
         elsif At_Pos < Text'Last and then Text (At_Pos + 1) in '!' | '?' then
            Pass (">");
         else
            declare
               Stop   : constant Natural := Index (Text, ">", At_Pos);
               Last   : constant Natural := (if Stop = 0 then Text'Last else Stop);
               Closes : constant Boolean := At_Pos < Last and then Text (At_Pos + 1) = '/';
               First  : constant Positive := (if Closes then At_Pos + 2 else At_Pos + 1);
            begin
               On_Tag
                 (Local_Name (Text (First .. Last)), Text (At_Pos .. Last),
                  Opens  => not Closes,
                  Closes => Closes or else (Last > At_Pos and then Text (Last - 1) = '/'));
               At_Pos := Last + 1;
            end;
         end if;
      end loop;
   end Scan;

   type Text_Access is access String;
   procedure Free is new Ada.Unchecked_Deallocation (String, Text_Access);

   --  Hand over the text of an entry, on the heap: a spreadsheet's may be
   --  long. Nothing is handed over of an entry that is no markup, as one that
   --  is encrypted is not.
   procedure With_Markup
     (Item : Zip_Packages.Zip_Package;
      Name : String;
      Use_It : not null access procedure (Text : String))
   is
      procedure Read_Copy (Copy : String) is
         package Stream_IO renames Ada.Streams.Stream_IO;
         File : Stream_IO.File_Type;
         Text : Text_Access;
      begin
         Hostkit.Fs.Open_Stream (File, Stream_IO.In_File, Copy);
         Text := new String (1 .. Natural (Stream_IO.Size (File)));
         String'Read (Stream_IO.Stream (File), Text.all);
         Stream_IO.Close (File);
         --  After the mark an UTF-8 text may begin with.
         for Index in Text'Range loop
            if Text (Index) = '<' then
               Use_It (Text.all);
               exit;
            end if;
            exit when Text (Index) not in
              ' ' | ASCII.HT | ASCII.LF | ASCII.CR
              | Character'Val (16#EF#) | Character'Val (16#BB#) | Character'Val (16#BF#);
         end loop;
         Free (Text);
      exception
         when others =>
            if Stream_IO.Is_Open (File) then
               Stream_IO.Close (File);
            end if;
            Free (Text);
            raise;
      end Read_Copy;
   begin
      if Zip_Packages.Holds (Item, Name, Max_Entry_Bytes) then
         Zip_Packages.With_Entry (Item, Name, Read_Copy'Access);
      end if;
   end With_Markup;

   --  Add a web page's text, as an e-book's chapter is one.
   procedure Add_Page (To : in out Writer; Page : String) is separate;

   --  A spreadsheet's number as it is shown: without the digits a computer's
   --  arithmetic leaves behind, or, for a date, as the day and time it counts,
   --  from 1900 or 1904; Value itself when it is no number.
   function Shown_Number (Value : String; Is_Date : Boolean; From_1904 : Boolean := False) return String is separate;

   package Name_Maps is new Ada.Containers.Indefinite_Hashed_Maps
     (Key_Type => String, Element_Type => String, Hash => Ada.Strings.Hash, Equivalent_Keys => "=");

   --  What an Office document's part relates to: the entry each id of its
   --  relations names.
   function Relations_Of (Item : Zip_Packages.Zip_Package; Part : String) return Name_Maps.Map is
      Folder : constant Natural := Index (Part, "/", Ada.Strings.Backward);
      Result : Name_Maps.Map;

      procedure Note (Name, Tag : String; Opens, Closes : Boolean) is
         pragma Unreferenced (Closes);
         Target : constant String := Decoded (Zip_Packages.Attribute (Tag, "Target"));
      begin
         if Opens and then Name = "Relationship" and then Target /= "" then
            Result.Include
              (Zip_Packages.Attribute (Tag, "Id"),
               (if Target (Target'First) = '/' then Target (Target'First + 1 .. Target'Last)
                else Zip_Packages.Entry_Of (Part, Zip_Packages.Unescaped (Target))));
         end if;
      end Note;

      procedure Ignore (Piece : String) is null;
      function Never return Boolean is (False);

      procedure Read_List (Text : String) is
      begin
         Scan (Text, Note'Access, Ignore'Access, Never'Access);
      end Read_List;
   begin
      With_Markup
        (Item, Part (Part'First .. Folder) & "_rels/" & Part (Folder + 1 .. Part'Last) & ".rels", Read_List'Access);
      return Result;
   end Relations_Of;

   --  The chapters of a book, in the order they are read in.
   procedure Read_Book (Item : Zip_Packages.Zip_Package; To : in out Writer) is separate;

   --  A LibreOffice document's body: text, slides or tables alike.
   procedure Read_Open_Document (Item : Zip_Packages.Zip_Package; To : in out Writer) is separate;

   --  A Word document's paragraphs and tables.
   procedure Read_Word (Item : Zip_Packages.Zip_Package; To : in out Writer) is separate;

   --  A presentation's slides, in their order.
   procedure Read_Slides (Item : Zip_Packages.Zip_Package; To : in out Writer) is separate;

   --  A workbook's sheets, row by row.
   procedure Read_Sheets (Item : Zip_Packages.Zip_Package; To : in out Writer) is separate;

   --  Read it; a book that was itself packed in another archive is not looked
   --  into for one more (Unpacked).
   function Read (Path : String; Unpacked : Boolean) return Text_Read is
      Item : constant Zip_Packages.Zip_Package := Zip_Packages.Opened (Path);
      To   : Writer;

      Kind_Of_Name : constant Held_Text :=
        Kind_Of (Files.Types.Regular_File_Item, "", Files.Name_Parts.Leaf_Of (Path));

      function Has (Name : String) return Boolean is (Zip_Packages.Holds (Item, Name, Max_Entry_Bytes));
   begin
      --  What is in it says what it is, whatever its name.
      if not Item.Readable then
         return To.Read;
      elsif Has ("word/document.xml") then
         Read_Word (Item, To);
      elsif Has ("ppt/presentation.xml") then
         Read_Slides (Item, To);
      elsif Has ("xl/workbook.xml") then
         Read_Sheets (Item, To);
      elsif Kind_Of_Name /= Document_Text
        and then Zip_Packages.Book_Package (Item, Zip_Packages.Book_Root (Item)) /= ""
      then
         Read_Book (Item, To);
      elsif not Unpacked and then Zip_Packages.Packed_Book (Item) /= "" and then Kind_Of_Name = Book_Text then
         declare
            Within : Text_Read;

            procedure Read_Copy (Copy : String) is
            begin
               Within := Read (Copy, Unpacked => True);
            end Read_Copy;
         begin
            Zip_Packages.With_Entry (Item, Zip_Packages.Packed_Book (Item), Read_Copy'Access);
            return Within;
         end;
      elsif Has ("content.xml") then
         Read_Open_Document (Item, To);
      end if;
      End_Line (To);
      return To.Read;
   exception
      when Error : others =>
         --  What was read of it is shown.
         Files.Diagnostics.Note (Error, "Files.File_System.Readable_Text");
         To.Read.Truncated := True;
         return To.Read;
   end Read;

   function Read (Path : String) return Text_Read is (Read (Path, Unpacked => False));

end Files.File_System.Readable_Text;
