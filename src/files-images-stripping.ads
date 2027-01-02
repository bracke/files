with Ada.Streams;

--  A picture file without what it says about itself: where and when a photo
--  was taken and with what, its author, its comments and the small picture
--  in it. The picture is the same, its bytes not packed anew; the way up it
--  is shown and its colour profile stay. Pure: the file is the caller's to
--  read and to write.
package Files.Images.Stripping is

   --  Copy a picture without its details.
   --
   --  @param Data The whole file.
   --  @param Put Called for each piece of the new file, in order.
   --  @return False when Data is no JPEG or PNG, or is broken: what was put
   --    is no picture then.
   function Strip
     (Data : Ada.Streams.Stream_Element_Array;
      Put  : not null access procedure (Bytes : Ada.Streams.Stream_Element_Array))
      return Boolean;

end Files.Images.Stripping;
