package body Files.Rendering.Labels.Testing is

   function Folder_Contents_Text (Info : Info_Snapshot) return UString
     renames Files.Rendering.Labels.Folder_Contents_Text;

   function Exposure_Text (Photo : Files.Extra_Info.Photo_Info) return UString
     renames Files.Rendering.Labels.Exposure_Text;

   function Location_Text (Photo : Files.Extra_Info.Photo_Info) return UString
     renames Files.Rendering.Labels.Location_Text;

end Files.Rendering.Labels.Testing;
