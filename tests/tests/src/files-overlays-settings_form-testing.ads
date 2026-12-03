with Guikit.Settings_Panel;

--  Test-only access to Files.Overlays.Settings_Form's private part.
package Files.Overlays.Settings_Form.Testing is

   --  The field descriptors for the settings panel, built from a draft
   --  (Files.Overlays.Settings_Form.Fields).
   --
   --  @param Draft The settings draft that supplies the values.
   --  @return The fields Begin_Edit and Set_Draft install.
   function Fields
     (Draft : Files.Settings.Settings_Draft)
      return Guikit.Settings_Panel.Field_Vectors.Vector;

end Files.Overlays.Settings_Form.Testing;
