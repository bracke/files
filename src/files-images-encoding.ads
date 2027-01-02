--  Writing a decoded picture as a file's bytes.
package Files.Images.Encoding is

   --  The formats a picture is written in.
   --  @enum PNG_Format Without loss, and with transparency.
   --  @enum JPEG_Format As a photo; what is transparent becomes white.
   type Picture_Format is (PNG_Format, JPEG_Format);

   --  A picture at another size.
   --
   --  @param Picture A decoded picture.
   --  @param Width The width wanted.
   --  @param Height The height wanted.
   --  @return It resized, smoothly.
   function Scaled (Picture : Decoded_Image; Width, Height : Positive) return Decoded_Image
     with Pre => Picture.Available;

   --  A part of a picture.
   --
   --  @param Picture A decoded picture.
   --  @param Left The part's first column, from 0.
   --  @param Top Its first row, from 0.
   --  @param Width Its width.
   --  @param Height Its height.
   --  @return The part, its pixels as they were.
   function Part_Of (Picture : Decoded_Image; Left, Top : Natural; Width, Height : Positive) return Decoded_Image
     with Pre => Picture.Available and then Left + Width <= Picture.Width and then Top + Height <= Picture.Height;

   --  Write Picture to Stream in Format.
   --
   --  @param Stream Where the file's bytes go.
   --  @param Picture A decoded picture.
   --  @param Format The format.
   --  @return False when the encoder refused it.
   function Write
     (Stream  : not null access Ada.Streams.Root_Stream_Type'Class;
      Picture : Decoded_Image;
      Format  : Picture_Format) return Boolean
     with Pre => Picture.Available;

end Files.Images.Encoding;
