with Files.Resources;

package body Files.Extracting.Testing is

   function Prepared (Sources : Source_List) return String is (Files.Extracting.Prepared (Sources));

   procedure Extract (Work : String) is
      Tables : Files.Text_Extraction.Character_Tables;
      Loaded : Boolean;
   begin
      Files.Text_Extraction.Load (Tables, Files.Resources.Share_Path ("files/text-encodings.data"), Loaded);
      if not Loaded then
         raise Program_Error with "the character tables are not found";
      end if;
      Files.Extracting.Extract (Work, Tables);
   end Extract;

end Files.Extracting.Testing;
