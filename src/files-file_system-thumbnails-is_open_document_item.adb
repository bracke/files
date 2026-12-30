with Files.Text_Basics;
with Files.Text_Case;

separate (Files.File_System.Thumbnails)
function Is_Open_Document_Item
  (Kind     : Files.Types.Item_Kind;
   Filetype : String;
   Name     : String)
   return Boolean is
begin
   return Kind = Files.Types.Regular_File_Item
     and then (Files.Text_Basics.Starts_With
                 (Files.Text_Case.To_Lower_Ascii (Filetype), "application/vnd.oasis.opendocument.")
               or else Files.File_Types.Normalized_Extension_Of (Name) in
                 "odt" | "ods" | "odp" | "odg" | "ott" | "ots" | "otp" | "otg");
end Is_Open_Document_Item;
