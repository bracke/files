separate (Files.File_System.Embedded_Pictures.Archived_Picture)
procedure Try_Book_Cover is
   use Ada.Strings.Fixed;
   use Files.File_System.Zip_Packages;

   Top  : constant String := Book_Root (Archive);
   Book : constant String := Book_Package (Archive, Top);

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
         Page  : constant String := Text_Of (Archive, Target, Max_Text_Bytes);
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
      List : constant String := Text_Of (Archive, Path, Max_Text_Bytes);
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
      Consider_Package (Book);
   end if;
   --  A book bought from Apple has its own pictures encrypted, and its cover
   --  beside them as it is.
   Try (Top & "iTunesArtwork");
end Try_Book_Cover;
