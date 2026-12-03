with Files.Folder_Size;

--  Test-only access to Files.Model.Folder_Sizes' private part.
package Files.Model.Folder_Sizes.Testing is

   --  Note finished measurements, measuring nothing again
   --  (Files.Model.Folder_Sizes.Note).
   --
   --  @param Model Window to update.
   --  @param Measured The finished measurements.
   procedure Note
     (Model    : in out Window_Model;
      Measured : Files.Folder_Size.Measurement_Vectors.Vector);

end Files.Model.Folder_Sizes.Testing;
