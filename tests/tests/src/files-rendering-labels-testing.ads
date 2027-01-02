with Files.Extra_Info;
--  What the suite reaches of Files.Rendering.Labels' private part, through
--  Files.Rendering.Testing (Labels is a private child of Files.Rendering).
package Files.Rendering.Labels.Testing is

   --  The info pane's contents line for a measured folder
   --  (Files.Rendering.Labels.Folder_Contents_Text).
   --
   --  @param Info A folder's info snapshot.
   --  @return The line as the pane shows it.
   function Folder_Contents_Text (Info : Info_Snapshot) return UString;

   --  @param Photo What a photo says.
   --  @return How it was taken, as the info pane says it.
   function Exposure_Text (Photo : Files.Extra_Info.Photo_Info) return UString;

   --  @param Photo What a photo says.
   --  @return Where it was taken, as the info pane says it.
   function Location_Text (Photo : Files.Extra_Info.Photo_Info) return UString;

end Files.Rendering.Labels.Testing;
