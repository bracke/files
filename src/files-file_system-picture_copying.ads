with Files.Images.Encoding;
with Files.Prompts;

--  A picture written to a new file, at another size or in another format.
package Files.File_System.Picture_Copying is

   --  Write the picture at Source to a new file at Target. It is upright
   --  there, and has none of what else Source holds (where it was taken, a
   --  thumbnail).
   --
   --  @param Source The picture.
   --  @param Target The file to make, whose folder is there.
   --  @param Size How large it is to be; No_Size for as large as it is.
   --  @param Format The format.
   --  @param Width Its width there, when it was written.
   --  @param Height Its height there, when it was written.
   --  @return Success, or the error key saying why not.
   function Copy_Picture
     (Source : String;
      Target : String;
      Size   : Files.Prompts.Picture_Size;
      Format : Files.Images.Encoding.Picture_Format;
      Width  : out Natural;
      Height : out Natural)
      return Mutation_Result;

end Files.File_System.Picture_Copying;
