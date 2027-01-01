with Ada.Streams;

--  A picture file turned by quarters without losing anything: the same
--  picture, its file's other contents kept. A JPEG is turned by the
--  orientation its EXIF block gives, its compressed picture untouched; a PNG
--  by its pixels, at whatever depth it holds them. Pure: the file is the
--  caller's to read and to write.
package Files.Images.Turning is

   --  Quarter turns clockwise.
   subtype Quarter_Turns is Positive range 1 .. 3;

   --  Turn a picture.
   --
   --  @param Data The whole file.
   --  @param Turns How far, clockwise.
   --  @param Put Called for each piece of the turned file, in order; not at
   --    all when the result is False.
   --  @return False when Data is no JPEG or PNG, is broken, holds an
   --    animation, or declares more pixels than files decodes.
   function Turn
     (Data  : Ada.Streams.Stream_Element_Array;
      Turns : Quarter_Turns;
      Put   : not null access procedure (Bytes : Ada.Streams.Stream_Element_Array))
      return Boolean;

end Files.Images.Turning;
