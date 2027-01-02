with Files.Images.Encoding;
with Files.Prompts;

--  A picture written to a new file: at another size or in another format, a
--  part of it, or the same without what it says about itself.
package Files.File_System.Picture_Copying is

   --  Write the picture at Source to a new file at Target. It is upright
   --  there, and has none of what else Source holds (where it was taken, a
   --  thumbnail).
   --
   --  @param Source The picture.
   --  @param Target The file to make, whose folder is there.
   --  @param Crop The part of it that is written; No_Crop for all.
   --  @param Size How large that is to be; No_Size for as large as it is.
   --  @param Format The format.
   --  @param Width Its width there, when it was written.
   --  @param Height Its height there, when it was written.
   --  @return Success, or the error key saying why not.
   function Copy_Picture
     (Source : String;
      Target : String;
      Crop   : Files.Prompts.Crop_Area;
      Size   : Files.Prompts.Picture_Size;
      Format : Files.Images.Encoding.Picture_Format;
      Width  : out Natural;
      Height : out Natural)
      return Mutation_Result;

   --  Write the JPEG or PNG at Source to a new file at Target without its
   --  details (Files.Images.Stripping), the picture itself byte for byte.
   --
   --  @param Source The picture.
   --  @param Target The file to make, whose folder is there.
   --  @return Success, or the error key saying why not.
   function Copy_Without_Details (Source : String; Target : String) return Mutation_Result;

end Files.File_System.Picture_Copying;
