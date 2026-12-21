package body Files.Session.Testing is

   function Path_For (Settings_Path : String) return String renames Files.Session.Path_For;

   function Parse (Text : String) return Window_Vectors.Vector renames Files.Session.Parse;

end Files.Session.Testing;
