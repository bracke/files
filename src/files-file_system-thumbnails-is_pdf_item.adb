with Files.Text_Case;

separate (Files.File_System.Thumbnails)
function Is_Pdf_Item
  (Kind     : Files.Types.Item_Kind;
   Filetype : String;
   Name     : String)
   return Boolean is
begin
   --  Illustrator saves a PDF beside its own data.
   return Kind = Files.Types.Regular_File_Item
     and then (Files.Text_Case.To_Lower_Ascii (Filetype) = "application/pdf"
               or else Files.File_Types.Normalized_Extension_Of (Name) in "pdf" | "ai");
end Is_Pdf_Item;
