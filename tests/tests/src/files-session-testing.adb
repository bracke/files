package body Files.Session.Testing is

   function Path_For (Settings_Path : String) return String renames Files.Session.Path_For;

   function Parse (Text : String) return Window_Vectors.Vector renames Files.Session.Parse;

   function Text_Of (Windows : Window_Vectors.Vector) return String renames Files.Session.Text_Of;

   function Copy_Path (Settings_Path : String; Number : Positive) return String renames Files.Session.Copy_Path;

   procedure Abandon (Copy : in out Running_Copy) is
   begin
      Hostkit.Lease_Files.Release (Copy.Lock);
   end Abandon;

end Files.Session.Testing;
