separate (Files.File_System.Readable_Text)
procedure Add_Page (To : in out Writer; Page : String) is
   --  How deep the page is in elements whose text is not read, and in ones
   --  whose lines are kept as they are.
   Hidden, Kept : Natural := 0;
   --  Whether a list began and no item of it yet.
   First_Item   : Boolean := False;

   procedure On_Tag (Name, Tag : String; Opens, Closes : Boolean) is
      pragma Unreferenced (Tag);
      Lower : constant String := Files.Text_Case.To_Lower_Ascii (Name);

      procedure Count (Depth : in out Natural) is
      begin
         if Opens and then not Closes then
            Depth := Depth + 1;
         elsif Closes and then not Opens and then Depth > 0 then
            Depth := Depth - 1;
         end if;
      end Count;
   begin
      if Lower in "head" | "script" | "style" | "svg" | "math" | "rt" | "rp" then
         Count (Hidden);
      elsif Hidden > 0 then
         null;
      elsif Lower in "p" | "h1" | "h2" | "h3" | "h4" | "h5" | "h6" | "blockquote" | "ul" | "ol" | "dl" | "table"
                   | "hr" | "section" | "figure"
      then
         End_Paragraph (To);
         First_Item := Opens and then Lower in "ul" | "ol";
      elsif Lower = "pre" then
         End_Paragraph (To);
         Count (Kept);
      elsif Lower in "td" | "th" then
         if Opens and then Length (To.Line) > 0 then
            To.Space := False;
            Put (To, Cell_Separator);
         end if;
      elsif Lower = "li" then
         End_Line (To);
         if Opens then
            --  No empty line between two items.
            To.Gap := To.Gap and then First_Item;
            First_Item := False;
         end if;
         To.Mark := Opens and then not Closes;
      elsif Lower in "br" | "div" | "tr" | "dt" | "dd" | "body" | "article" | "aside" | "header" | "footer"
                   | "figcaption" | "nav"
      then
         End_Line (To);
      end if;
   end On_Tag;

   procedure On_Text (Piece : String) is
      First : Positive := Piece'First;
   begin
      if Hidden > 0 then
         return;
      elsif Kept = 0 then
         Put_Words (To, Piece);
         return;
      end if;
      for Index in Piece'Range loop
         if Piece (Index) = ASCII.LF then
            Put (To, Piece (First .. Index - 1));
            End_Line (To);
            First := Index + 1;
         end if;
      end loop;
      Put (To, Piece (First .. Piece'Last));
   end On_Text;

   function Done return Boolean is (Is_Full (To));
begin
   Scan (Page, On_Tag'Access, On_Text'Access, Done'Access);
   End_Paragraph (To);
end Add_Page;
