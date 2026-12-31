with Files.Images;
with Files.Types;

--  The picture a file of another kind holds of itself: a music file's cover,
--  an e-book's, the first page a LibreOffice document was saved with, a
--  drawing's or a model's preview. It is the file's thumbnail and what Quick
--  Look shows of it.
package Files.File_System.Embedded_Pictures is

   --  Whether an item is of a kind that may hold a picture: one that holds
   --  none keeps its icon.
   --
   --  @param Kind Filesystem item kind.
   --  @param Filetype Detected filetype identifier, which says so of a name
   --  without an extension.
   --  @param Name File name to inspect.
   --  @return True for a regular file typed or named as such a file.
   function May_Hold_Picture
     (Kind     : Files.Types.Item_Kind;
      Filetype : String;
      Name     : String)
      return Boolean;

   --  Whether the picture is what the file is, as an image's is: a Photoshop
   --  or OpenRaster drawing. Its size is then the file's to show.
   --
   --  @param Name File name to inspect.
   --  @return True for such a drawing's name.
   function Is_Picture_File (Name : String) return Boolean;

   --  Whether a file named as one that holds a picture is a text instead: a
   --  certificate's key is named as a Keynote presentation is.
   --
   --  @param Path File to read.
   --  @return True for a .key, .pages, .numbers or .blend file that holds text.
   function Is_Text_Instead (Path : String) return Boolean;

   --  Decode a file's picture: the one it holds where its name, or its first
   --  bytes when the name says nothing, make it such a file, and the file
   --  itself as an image otherwise.
   --
   --  @param Path File to read.
   --  @param Max_Size The longest side to decode to
   --  (Files.Images.Decode_Image_To_Pixels).
   --  @return The picture; not available when there is none or it cannot be
   --  decoded.
   function Decode (Path : String; Max_Size : Natural) return Files.Images.Decoded_Image;

end Files.File_System.Embedded_Pictures;
