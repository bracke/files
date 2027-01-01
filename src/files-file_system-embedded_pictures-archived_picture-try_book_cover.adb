separate (Files.File_System.Embedded_Pictures.Archived_Picture)
procedure Try_Book_Cover is
   use Ada.Strings.Fixed;

   --  The value of Tag's attribute Name; "" when it has none.
   function Attribute (Tag, Name : String) return String is
      From : Natural := Tag'First;
   begin
      loop
         From := Index (Tag, Name & "=", From);
         if From = 0 then
            return "";
         elsif From > Tag'First and then Tag (From - 1) in ' ' | ASCII.HT | ASCII.LF | ASCII.CR
           and then From + Name'Length + 1 <= Tag'Last
           and then Tag (From + Name'Length + 1) in '"' | '''
         then
            declare
               Start : constant Positive := From + Name'Length + 2;
               Stop  : constant Natural := Index (Tag, [1 => Tag (Start - 1)], Start);
            begin
               return (if Stop = 0 then "" else Tag (Start .. Stop - 1));
            end;
         end if;
         From := From + 1;
      end loop;
   end Attribute;

   --  The attribute Wanted of the first element Element, whatever its
   --  namespace prefix, whose attribute Key holds the word Value.
   function Found (Text, Element, Key, Value, Wanted : String) return String is
      From : Natural := Text'First;
      Stop : Natural;
   begin
      while From <= Text'Last loop
         From := Index (Text, "<", From);
         exit when From = 0;
         Stop := Index (Text, ">", From);
         exit when Stop = 0;
         declare
            Tag   : constant String := Text (From .. Stop);
            Space : constant Natural := Index (Tag, Ada.Strings.Maps.To_Set (" " & ASCII.HT & ASCII.LF & ASCII.CR));
            Named : constant String := (if Space = 0 then "" else Tag (Tag'First + 1 .. Space - 1));
         begin
            if (Named = Element or else Tail (Named, Element'Length + 1) = ":" & Element)
              and then (Key = "" or else Index (" " & Attribute (Tag, Key) & " ", " " & Value & " ") > 0)
              and then Attribute (Tag, Wanted) /= ""
            then
               return Attribute (Tag, Wanted);
            end if;
         end;
         From := Stop + 1;
      end loop;
      return "";
   end Found;

   --  A reference's percent escapes undone.
   function Unescaped (Reference : String) return String is
      Result : Unbounded_String;
      At_Pos : Positive := Reference'First;
   begin
      while At_Pos <= Reference'Last loop
         if Reference (At_Pos) = '%' and then At_Pos + 2 <= Reference'Last
           and then (for all C of Reference (At_Pos + 1 .. At_Pos + 2) => C in '0' .. '9' | 'a' .. 'f' | 'A' .. 'F')
         then
            Append (Result, Character'Val (Natural'Value ("16#" & Reference (At_Pos + 1 .. At_Pos + 2) & "#")));
            At_Pos := At_Pos + 3;
         else
            Append (Result, Reference (At_Pos));
            At_Pos := At_Pos + 1;
         end if;
      end loop;
      return To_String (Result);
   end Unescaped;

   --  Reference as an entry's name: from the folder of the entry Base.
   function Entry_Of (Base, Reference : String) return String is
      Folder : Natural := Index (Base, "/", Ada.Strings.Backward);
      Start  : Positive := Reference'First;
   begin
      while Files.Text_Basics.Starts_With (Reference (Start .. Reference'Last), "../") loop
         Start := Start + 3;
         Folder := (if Folder <= Base'First then 0
                    else Index (Base (Base'First .. Folder - 1), "/", Ada.Strings.Backward));
      end loop;
      return (if Folder = 0 then "" else Base (Base'First .. Folder)) & Reference (Start .. Reference'Last);
   end Entry_Of;

   Container : constant String := "META-INF/container.xml";

   --  The folder a book is packed in, with its "/": "" for one packed as the
   --  format says, its container at the top; else the one folder at the top
   --  that holds a container, as some programs pack the whole unpacked book.
   function Root return String is
      Result : Unbounded_String;
   begin
      if Holds (Container, Max_Text_Bytes) then
         return "";
      end if;
      for Item of Entries loop
         declare
            Name  : constant String := To_String (Item.Name);
            First : constant Natural := Index (Name, "/");
         begin
            if First > Name'First and then Name (First + 1 .. Name'Last) = Container
              --  What macOS adds beside the files.
              and then Name (Name'First .. First - 1) /= "__MACOSX"
            then
               if Length (Result) > 0 then
                  return "";
               end if;
               Result := To_Unbounded_String (Name (Name'First .. First));
            end if;
         end;
      end loop;
      return To_String (Result);
   end Root;

   Top  : constant String := Root;
   Book : constant String := Found (Text_Of (Top & Container), "rootfile", "", "", "full-path");

   --  Try the picture Reference names from the entry Base: itself, or the
   --  first one on it where it is a page.
   procedure Consider (Base, Reference : String) is
      Anchor : constant Natural := Index (Reference, "#");
      Plain  : constant String :=
        Unescaped (if Anchor = 0 then Reference else Reference (Reference'First .. Anchor - 1));
      Target : constant String := Entry_Of (Base, Plain);
   begin
      if Plain = "" or else Result.Available then
         return;
      elsif Files.File_Types.Normalized_Extension_Of (Target) not in "html" | "htm" | "xhtml" | "xml" then
         Try (Target);
         return;
      end if;
      declare
         Page  : constant String := Text_Of (Target);
         Image : constant String := Found (Page, "img", "", "", "src");
         Drawn : constant String := Found (Page, "image", "", "", "xlink:href");
         Named : constant String :=
           (if Image /= "" then Image elsif Drawn /= "" then Drawn else Found (Page, "image", "", "", "href"));
      begin
         if Named /= "" then
            Try (Entry_Of (Target, Unescaped (Named)));
         end if;
      end;
   end Consider;
   --  Try the cover the package in the entry Path names.
   procedure Consider_Package (Path : String) is
      List : constant String := Text_Of (Path);
      Id   : constant String := Found (List, "meta", "name", "cover", "content");
   begin
      --  EPUB 3 marks the cover; EPUB 2 names its id in the metadata, some
      --  books its file there instead; and the guide may name its page.
      Consider (Path, Found (List, "item", "properties", "cover-image", "href"));
      if Id /= "" then
         Consider (Path, Found (List, "item", "id", Id, "href"));
         Consider (Path, Found (List, "item", "href", Id, "href"));
      end if;
      Consider (Path, Found (List, "reference", "type", "cover", "href"));
   end Consider_Package;
begin
   if Book /= "" then
      Consider_Package (Top & Unescaped (Book));
   end if;
   --  A book bought from Apple has its own pictures encrypted, and its cover
   --  beside them as it is.
   Try (Top & "iTunesArtwork");
end Try_Book_Cover;
