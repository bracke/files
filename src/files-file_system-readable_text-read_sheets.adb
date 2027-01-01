with Ada.Containers.Vectors;
separate (Files.File_System.Readable_Text)
procedure Read_Sheets (Item : Zip_Packages.Zip_Package; To : in out Writer) is
   --  No row is shown with more empty cells than this before one that is not.
   Most_Empty : constant := 32;

   package Flag_Vectors is new Ada.Containers.Vectors (Natural, Boolean);

   Listing   : constant String := "xl/workbook.xml";
   Parts     : constant Name_Maps.Map := Relations_Of (Item, Listing);
   --  The texts the sheets' cells share, from 0.
   package Text_Vectors is new Ada.Containers.Vectors (Natural, Unbounded_String);
   Shared    : Text_Vectors.Vector;
   --  For each cell style, whether it shows a number as a date or a time.
   Dated     : Flag_Vectors.Vector;
   From_1904 : Boolean := False;

   procedure Ignore (Piece : String) is null;
   function Done return Boolean is (Is_Full (To));
   function Never return Boolean is (False);

   function Number_Of (Text : String) return Natural is
     (if Text'Length in 1 .. 9 and then (for all C of Text => C in '0' .. '9') then Natural'Value (Text) else 0);

   procedure Read_Shared (Text : String) is
      --  In a text; the depth in the reading of a word, beside it.
      In_Text : Boolean := False;
      Beside  : Boolean := False;
      Held    : Unbounded_String;

      procedure On_Tag (Name, Tag : String; Opens, Closes : Boolean) is
         pragma Unreferenced (Tag);
      begin
         if Name = "t" then
            In_Text := Opens and then not Closes;
         elsif Name = "rPh" then
            Beside := Opens and then not Closes;
         elsif Name = "si" and then Closes then
            Shared.Append (Held);
            Held := Null_Unbounded_String;
         end if;
      end On_Tag;

      procedure On_Text (Piece : String) is
      begin
         if In_Text and then not Beside then
            Append (Held, Piece);
         end if;
      end On_Text;
   begin
      Scan (Text, On_Tag'Access, On_Text'Access, Never'Access);
   end Read_Shared;

   procedure Read_Styles (Text : String) is
      Codes   : Name_Maps.Map;
      In_Used : Boolean := False;

      --  Whether a number format shows a day or a time: one of its letters,
      --  outside what it quotes or brackets.
      function Is_Dated (Id : String) return Boolean is
         Quoted, Bracketed : Boolean := False;
      begin
         if Number_Of (Id) in 14 .. 22 | 45 .. 47 then
            return True;
         elsif not Codes.Contains (Id) then
            return False;
         end if;
         for C of Codes (Id) loop
            case C is
               when '"' => Quoted := not Quoted;
               when '[' => Bracketed := True;
               when ']' => Bracketed := False;
               when 'd' | 'D' | 'm' | 'M' | 'y' | 'Y' | 'h' | 'H' | 's' | 'S' =>
                  if not Quoted and then not Bracketed then
                     return True;
                  end if;
               when others => null;
            end case;
         end loop;
         return False;
      end Is_Dated;

      procedure On_Tag (Name, Tag : String; Opens, Closes : Boolean) is
      begin
         if Name = "numFmt" and then Opens then
            Codes.Include
              (Zip_Packages.Attribute (Tag, "numFmtId"), Decoded (Zip_Packages.Attribute (Tag, "formatCode")));
         elsif Name = "cellXfs" then
            In_Used := Opens and then not Closes;
         elsif Name = "xf" and then Opens and then In_Used then
            Dated.Append (Is_Dated (Zip_Packages.Attribute (Tag, "numFmtId")));
         end if;
      end On_Tag;
   begin
      Scan (Text, On_Tag'Access, Ignore'Access, Never'Access);
   end Read_Styles;

   procedure Read_Sheet (Text : String) is
      --  What the cell is, where it stands, and what it holds.
      Kind    : Unbounded_String;
      Style   : Natural := 0;
      Column  : Natural := 0;
      Held    : Unbounded_String;
      In_Held : Boolean := False;
      --  The last column of the row that was written.
      Written : Natural := 0;

      --  The column a cell's name begins with: 1 for A, 27 for AA.
      function Column_Of (Name : String) return Natural is
         Result : Natural := 0;
      begin
         for C of Name loop
            exit when C not in 'A' .. 'Z' or else Result > 16_384;
            Result := Result * 26 + Character'Pos (C) - Character'Pos ('A') + 1;
         end loop;
         return Result;
      end Column_Of;

      function Shown return String is
         Said : constant String := To_String (Held);
      begin
         if Kind = "s" then
            return (if Said /= "" and then Number_Of (Said) < Natural (Shared.Length)
                    then To_String (Shared (Number_Of (Said))) else "");
         elsif Kind = "" or else Kind = "n" then
            return Shown_Number
              (Said, Style < Natural (Dated.Length) and then Dated (Style), From_1904);
         end if;
         return Said;
      end Shown;

      procedure On_Tag (Name, Tag : String; Opens, Closes : Boolean) is
      begin
         if Name = "row" then
            End_Line (To);
            Written := 0;
            Column := 0;
         elsif Name = "c" then
            if Opens then
               Kind := To_Unbounded_String (Zip_Packages.Attribute (Tag, "t"));
               Style := Number_Of (Zip_Packages.Attribute (Tag, "s"));
               Column :=
                 (if Column_Of (Zip_Packages.Attribute (Tag, "r")) > 0
                  then Column_Of (Zip_Packages.Attribute (Tag, "r")) else Column + 1);
               Held := Null_Unbounded_String;
            end if;
            if Closes and then Shown /= "" then
               if Column > Natural'Max (Written, 1) then
                  To.Space := False;
                  Put (To, Natural'Min (Column - Natural'Max (Written, 1), Most_Empty) * Cell_Separator);
               end if;
               Put_Words (To, Shown);
               Written := Column;
            end if;
         elsif Name in "v" | "t" then
            In_Held := Opens and then not Closes;
         end if;
      end On_Tag;

      procedure On_Text (Piece : String) is
      begin
         if In_Held then
            Append (Held, Piece);
         end if;
      end On_Text;
   begin
      Scan (Text, On_Tag'Access, On_Text'Access, Done'Access);
      End_Paragraph (To);
   end Read_Sheet;

   procedure On_Listed (Name, Tag : String; Opens, Closes : Boolean) is
      pragma Unreferenced (Closes);
      Id : constant String := Zip_Packages.Attribute (Tag, "r:id");
   begin
      if Opens and then Name = "workbookPr" then
         From_1904 := Zip_Packages.Attribute (Tag, "date1904") in "1" | "true";
      elsif Opens and then Name = "sheet" and then Parts.Contains (Id) then
         Put (To, Decoded (Zip_Packages.Attribute (Tag, "name")));
         End_Paragraph (To);
         With_Markup (Item, Parts (Id), Read_Sheet'Access);
      end if;
   end On_Listed;

   procedure Read_List (Text : String) is
   begin
      Scan (Text, On_Listed'Access, Ignore'Access, Done'Access);
   end Read_List;
begin
   With_Markup (Item, "xl/sharedStrings.xml", Read_Shared'Access);
   With_Markup (Item, "xl/styles.xml", Read_Styles'Access);
   With_Markup (Item, Listing, Read_List'Access);
end Read_Sheets;
