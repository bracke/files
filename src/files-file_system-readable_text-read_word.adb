separate (Files.File_System.Readable_Text)
procedure Read_Word (Item : Zip_Packages.Zip_Package; To : in out Writer) is
   --  In a run's text; the depth in a second version of a drawing, for
   --  programs that cannot read the first; and in a table's cells.
   In_Text : Boolean := False;
   Hidden  : Natural := 0;
   Cells   : Natural := 0;
   --  Whether the paragraph has any text.
   Written : Boolean := False;

   procedure On_Tag (Name, Tag : String; Opens, Closes : Boolean) is
      pragma Unreferenced (Tag);
   begin
      if Name = "Fallback" then
         Hidden := (if Opens and then not Closes then Hidden + 1 elsif Opens then Hidden
                    else Natural'Max (Hidden, 1) - 1);
      elsif Hidden > 0 then
         null;
      elsif Name = "t" then
         In_Text := Opens and then not Closes;
      elsif Name = "tab" and then Opens and then Written then
         Put (To, "    ");
      elsif Name in "br" | "cr" and then Opens then
         if Cells > 0 then
            To.Space := True;
         else
            End_Line (To);
         end if;
      elsif Name = "noBreakHyphen" and then Opens then
         Put (To, "-");
      elsif Name = "p" then
         if Cells > 0 then
            To.Space := True;
         elsif Closes then
            End_Line (To);
            if not Written then
               To.Gap := True;
            end if;
         end if;
         Written := False;
      elsif Name = "tc" then
         if Opens then
            if Cells = 0 and then Length (To.Line) > 0 then
               To.Space := False;
               Put (To, Cell_Separator);
            end if;
            Cells := Cells + 1;
         elsif Cells > 0 then
            Cells := Cells - 1;
         end if;
      elsif Name = "tr" and then Cells = 0 then
         End_Line (To);
      elsif Name = "tbl" and then Cells = 0 then
         End_Paragraph (To);
      end if;
   end On_Tag;

   procedure On_Text (Piece : String) is
   begin
      if In_Text and then Hidden = 0 then
         Put (To, Piece);
         Written := Written or else Piece /= "";
      end if;
   end On_Text;

   function Done return Boolean is (Is_Full (To));

   procedure Add (Text : String) is
   begin
      Scan (Text, On_Tag'Access, On_Text'Access, Done'Access);
   end Add;
begin
   With_Markup (Item, "word/document.xml", Add'Access);
end Read_Word;
