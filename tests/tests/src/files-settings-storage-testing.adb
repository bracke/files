package body Files.Settings.Storage.Testing is

   function Save_Text
     (Path : String;
      Text : String)
      return Settings_Write_Result renames Files.Settings.Storage.Save_Text;

   function Write
     (Settings_Path : String;
      Settings      : in out Settings_Model)
      return Settings_Write_Result renames Files.Settings.Storage.Write;

   function Files_Written return Natural renames Files.Settings.Storage.Files_Written;

   function Default_Settings_Path
     (Home_Path : String)
      return String renames Files.Settings.Storage.Default_Settings_Path;

   function Merged_Settings (Base, Mine, Theirs : Settings_Model) return Settings_Model
     renames Files.Settings.Storage.Merged_Settings;

end Files.Settings.Storage.Testing;
