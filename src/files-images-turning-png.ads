--  Turning a PNG by its pixels, at the depth it holds them.
private package Files.Images.Turning.PNG is

   --  @param Data The whole file, which starts as a PNG.
   --  @param Turns How far, clockwise.
   --  @param Put Called for each piece of the turned file, in order.
   --  @return False, nothing put, when Data is broken, animated, or declares
   --    more pixels than files decodes.
   function Turn
     (Data  : Ada.Streams.Stream_Element_Array;
      Turns : Quarter_Turns;
      Put   : not null access procedure (Bytes : Ada.Streams.Stream_Element_Array))
      return Boolean;

end Files.Images.Turning.PNG;
