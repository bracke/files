with Files.Name_Parts;

separate (Files.File_System.Thumbnails)
function Thumbnail_Cache_Key
  (Source_Path : String)
   return String
is
   --  Which decoding the cached pixels came from. Raise it whenever a
   --  decoder comes to give different pixels for the same file (a photo
   --  turned as its orientation says, a fixed codec): the thumbnails made
   --  before are then not found again, and are pruned with the oldest.
   Decoder_Generation : constant String := "2";
   --  The same for a picture. The third has none for a broken one, which was
   --  given a coloured pattern before.
   Picture_Generation : constant String := "3";
   --  The same for a text file's page, drawn here rather than decoded, so a
   --  change to the page makes no picture again.
   Page_Generation    : constant String := "page-3";
   Leaf               : constant String := Files.Name_Parts.Leaf_Of (Source_Path);
   Pictured           : constant Boolean :=
     Is_Pdf_Item (Files.Types.Regular_File_Item, "", Leaf)
     or else Is_Video_Item (Files.Types.Regular_File_Item, Leaf);
begin
   return Files.File_System.Digests.SHA256_Hex
     ((if Is_Image_Item (Files.Types.Regular_File_Item, "", Leaf, "") then Picture_Generation
      elsif Pictured then Decoder_Generation else Page_Generation) & ASCII.NUL & Source_Path & ASCII.NUL
      & Files.File_Identities.Token (Source_Path) & ASCII.NUL
      & Files.File_Identities.Revision (Source_Path));
end Thumbnail_Cache_Key;
