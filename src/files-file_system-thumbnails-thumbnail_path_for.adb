with Files.Text_Basics;

separate (Files.File_System.Thumbnails)
function Thumbnail_Path_For
  (Source_Path      : String;
   Cache_Directory : String;
   Size            : Positive := Thumbnail_Size)
   return String is
begin
   return
     Hostkit.Fs.Join
       (Cache_Directory,
        "thumb_"
        & Sanitized_Thumbnail_Extension (Source_Path)
        & "_"
        & Files.Text_Basics.Natural_Text (Size)
        & "_"
        & Thumbnail_Cache_Key (Source_Path)
        & ".ppm");
end Thumbnail_Path_For;
