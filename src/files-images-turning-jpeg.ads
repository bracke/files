--  Turning a JPEG by the orientation its EXIF block gives.
private package Files.Images.Turning.JPEG is

   --  @param Data The whole file.
   --  @param Turns How far, clockwise.
   --  @param Put Called for each piece of the turned file, in order.
   --  @return False, nothing put, when Data is no whole JPEG, or its EXIF
   --    block is broken or has no room for an orientation.
   function Turn
     (Data  : Ada.Streams.Stream_Element_Array;
      Turns : Quarter_Turns;
      Put   : not null access procedure (Bytes : Ada.Streams.Stream_Element_Array))
      return Boolean;

end Files.Images.Turning.JPEG;
