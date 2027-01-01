separate (Files.File_System.Readable_Text)
procedure Read_Book (Item : Zip_Packages.Zip_Package; To : in out Writer) is
   Listing : constant String := Zip_Packages.Book_Package (Item, Zip_Packages.Book_Root (Item));
   --  The entries the package lists, by their ids.
   Parts : Name_Maps.Map;

   procedure Add (Page : String) is
   begin
      Add_Page (To, Page);
   end Add;

   procedure On_Tag (Name, Tag : String; Opens, Closes : Boolean) is
      pragma Unreferenced (Closes);
   begin
      if not Opens then
         return;
      elsif Name = "item" then
         --  The list of chapters is no chapter.
         if Zip_Packages.Found (Tag, "item", "properties", "nav", "href") = "" then
            Parts.Include
              (Zip_Packages.Attribute (Tag, "id"),
               Zip_Packages.Entry_Of
                 (Listing, Zip_Packages.Unescaped (Decoded (Zip_Packages.Attribute (Tag, "href")))));
         end if;
      elsif Name = "itemref" then
         declare
            Id : constant String := Zip_Packages.Attribute (Tag, "idref");
         begin
            if Parts.Contains (Id) then
               With_Markup (Item, Parts (Id), Add'Access);
            end if;
         end;
      end if;
   end On_Tag;

   procedure Ignore (Piece : String) is null;
   function Done return Boolean is (Is_Full (To));
begin
   Scan
     (Zip_Packages.Text_Of (Item, Listing, Max_Package_Bytes), On_Tag'Access, Ignore'Access, Done'Access);
end Read_Book;
