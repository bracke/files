separate (Files.File_System.Readable_Text)
procedure Read_Slides (Item : Zip_Packages.Zip_Package; To : in out Writer) is
   Listing : constant String := "ppt/presentation.xml";
   Parts   : constant Name_Maps.Map := Relations_Of (Item, Listing);
   In_Text : Boolean := False;
   Cells   : Natural := 0;

   procedure On_Tag (Name, Tag : String; Opens, Closes : Boolean) is
      pragma Unreferenced (Tag);
   begin
      if Name = "t" then
         In_Text := Opens and then not Closes;
      elsif Name = "tc" then
         if Opens then
            if Length (To.Line) > 0 then
               To.Space := False;
               Put (To, Cell_Separator);
            end if;
            Cells := Cells + 1;
         elsif Cells > 0 then
            Cells := Cells - 1;
         end if;
      elsif (Name = "p" and then Closes) or else Name = "br" then
         if Cells > 0 then
            To.Space := True;
         else
            End_Line (To);
         end if;
      elsif Name = "tr" then
         End_Line (To);
      end if;
   end On_Tag;

   procedure On_Text (Piece : String) is
   begin
      if In_Text then
         Put (To, Piece);
      end if;
   end On_Text;

   function Done return Boolean is (Is_Full (To));

   procedure Add_Slide (Text : String) is
   begin
      Scan (Text, On_Tag'Access, On_Text'Access, Done'Access);
      End_Paragraph (To);
   end Add_Slide;

   procedure On_Listed (Name, Tag : String; Opens, Closes : Boolean) is
      pragma Unreferenced (Closes);
      Id : constant String := Zip_Packages.Attribute (Tag, "r:id");
   begin
      if Opens and then Name = "sldId" and then Parts.Contains (Id) then
         With_Markup (Item, Parts (Id), Add_Slide'Access);
      end if;
   end On_Listed;

   procedure Ignore (Piece : String) is null;

   procedure Read_List (Text : String) is
   begin
      Scan (Text, On_Listed'Access, Ignore'Access, Done'Access);
   end Read_List;
begin
   With_Markup (Item, Listing, Read_List'Access);
end Read_Slides;
