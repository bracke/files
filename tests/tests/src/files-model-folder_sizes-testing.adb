package body Files.Model.Folder_Sizes.Testing is

   procedure Note
     (Model    : in out Window_Model;
      Measured : Files.Folder_Size.Measurement_Vectors.Vector) renames Files.Model.Folder_Sizes.Note;

end Files.Model.Folder_Sizes.Testing;
