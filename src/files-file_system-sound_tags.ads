with Files.Media_Facts;

--  What a music file says of itself -- its title, artist, album -- read from
--  it and written into a copy of it, the sound untouched.
package Files.File_System.Sound_Tags is

   --  What the file at Path says.
   --
   --  @param Path A music file.
   --  @param Values Each field's text, "" where it has none.
   --  @return Whether its details can be read and changed.
   function Read (Path : String; Values : out Files.Media_Facts.Sound_Details) return Boolean;

   --  Write the file at Path to Staged with one field changed.
   --
   --  @param Path A music file; it stays as it is.
   --  @param Staged A new file to make.
   --  @param Field What to change.
   --  @param Value What it is to say, in UTF-8; "" takes the field out.
   --  @return Success once Staged says so; else the reason.
   function Write_Changed
     (Path   : String;
      Staged : String;
      Field  : Files.Media_Facts.Sound_Field;
      Value  : String) return Mutation_Result;

end Files.File_System.Sound_Tags;
