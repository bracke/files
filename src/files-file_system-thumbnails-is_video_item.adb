with Videolib.Formats;

separate (Files.File_System.Thumbnails)
function Is_Video_Item
  (Kind : Files.Types.Item_Kind;
   Name : String)
   return Boolean is
begin
   return Kind = Files.Types.Regular_File_Item
     and then not Is_Image_Item (Kind, "", Name, "")
     --  A .ts is far more often TypeScript than a transport stream.
     and then not Is_Text_Item (Kind, "", Name)
     and then Videolib.Formats.Is_Supported_Extension (Files.File_Types.Normalized_Extension_Of (Name));
end Is_Video_Item;
