separate (Files.File_System.Readable_Text)
procedure Read_Open_Document (Item : Zip_Packages.Zip_Package; To : in out Writer) is
   --  No row is shown with more empty cells than this before one that is not.
   Most_Empty : constant := 32;

   In_Body : Boolean := False;
   --  How deep in an element that is not read, and in a cell of a table.
   Hidden  : Natural := 0;
   Cells   : Natural := 0;
   --  The cells passed since the last text in the row.
   Passed  : Natural := 0;

   --  The number Attribute says; 1 when it says none.
   function Times (Tag, Attribute : String) return Natural is
      Said : constant String := Zip_Packages.Attribute (Tag, Attribute);
   begin
      return
        (if Said'Length in 1 .. 6 and then (for all C of Said => C in '0' .. '9') then Natural'Value (Said) else 1);
   end Times;

   procedure Put_Passed is
   begin
      if Cells > 0 and then Passed > 0 then
         To.Space := False;
         Put (To, Natural'Min (Passed, Most_Empty) * Cell_Separator);
         Passed := 0;
      end if;
   end Put_Passed;

   procedure On_Tag (Name, Tag : String; Opens, Closes : Boolean) is
   begin
      if Name = "body" then
         In_Body := Opens;
      elsif Name in "annotation" | "tracked-changes" | "forms" | "notes" | "script" | "binary-data" then
         if Opens and then not Closes then
            Hidden := Hidden + 1;
         elsif Closes and then not Opens and then Hidden > 0 then
            Hidden := Hidden - 1;
         end if;
      elsif not In_Body or else Hidden > 0 then
         null;
      elsif Name in "p" | "h" then
         if Cells > 0 then
            --  A cell is one line, whatever is in it.
            To.Space := True;
         elsif Name = "h" then
            End_Paragraph (To);
         elsif Opens and then Closes then
            End_Paragraph (To);
         else
            End_Line (To);
         end if;
      elsif Name = "line-break" then
         if Cells > 0 then
            To.Space := True;
         else
            End_Line (To);
         end if;
      elsif Name = "tab" then
         Put (To, "    ");
      elsif Name = "s" and then Opens then
         Put (To, Natural'Min (Times (Tag, "text:c"), 80) * ' ');
      elsif Name in "table-cell" | "covered-table-cell" then
         if Opens then
            Cells := Cells + 1;
         end if;
         if Closes then
            Cells := Natural'Max (Cells, 1) - 1;
            Passed := Passed + Times (Tag, "table:number-columns-repeated");
         end if;
      elsif Name = "table-row" and then Cells = 0 then
         End_Line (To);
         Passed := 0;
      elsif Name = "table" and then Cells = 0 then
         End_Paragraph (To);
         if Opens and then Zip_Packages.Holds (Item, "mimetype", 200)
           and then Index (Zip_Packages.Text_Of (Item, "mimetype", 200), "spreadsheet") > 0
         then
            Put (To, Decoded (Zip_Packages.Attribute (Tag, "table:name")));
            End_Paragraph (To);
         end if;
      elsif Name = "page" then
         End_Paragraph (To);
      end if;
   end On_Tag;

   procedure On_Text (Piece : String) is
   begin
      if In_Body and then Hidden = 0 and then (for some C of Piece => C not in ' ' | ASCII.LF | ASCII.CR | ASCII.HT)
      then
         Put_Passed;
         Put_Words (To, Piece);
      elsif In_Body and then Hidden = 0 and then Piece /= "" then
         To.Space := True;
      end if;
   end On_Text;

   function Done return Boolean is (Is_Full (To));

   procedure Add (Text : String) is
   begin
      Scan (Text, On_Tag'Access, On_Text'Access, Done'Access);
   end Add;
begin
   With_Markup (Item, "content.xml", Add'Access);
end Read_Open_Document;
