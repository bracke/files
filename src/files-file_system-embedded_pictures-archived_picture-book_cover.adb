separate (Files.File_System.Embedded_Pictures.Archived_Picture)
function Book_Cover return String is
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

   Book : constant String := Found (Text_Of ("META-INF/container.xml"), "rootfile", "", "", "full-path");
begin
   if Book = "" then
      return "";
   end if;
   declare
      List  : constant String := Text_Of (Book);
      --  EPUB 3 marks the cover; EPUB 2 names its id in the metadata.
      Newer : constant String := Found (List, "item", "properties", "cover-image", "href");
      Id    : constant String := Found (List, "meta", "name", "cover", "content");
      Cover : constant String :=
        (if Newer /= "" then Newer elsif Id /= "" then Found (List, "item", "id", Id, "href") else "");
   begin
      return (if Cover = "" then "" else Entry_Of (Book, Unescaped (Cover)));
   end;
end Book_Cover;
