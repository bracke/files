--  What the suite reaches of Files.Rendering.Labels' private part, through
--  Files.Rendering.Testing (Labels is a private child of Files.Rendering).
package Files.Rendering.Labels.Testing is

   --  The info pane's contents line for a measured folder
   --  (Files.Rendering.Labels.Folder_Contents_Text).
   --
   --  @param Info A folder's info snapshot.
   --  @return The line as the pane shows it.
   function Folder_Contents_Text (Info : Info_Snapshot) return UString;

end Files.Rendering.Labels.Testing;
