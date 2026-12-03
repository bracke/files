package body Files.Overlays.Settings_Form.Testing is

   function Fields
     (Draft : Files.Settings.Settings_Draft)
      return Guikit.Settings_Panel.Field_Vectors.Vector
     renames Files.Overlays.Settings_Form.Fields;

end Files.Overlays.Settings_Form.Testing;
