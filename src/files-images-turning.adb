with Files.Images.Turning.JPEG;
with Files.Images.Turning.PNG;

package body Files.Images.Turning is

   function Turn
     (Data  : Ada.Streams.Stream_Element_Array;
      Turns : Quarter_Turns;
      Put   : not null access procedure (Bytes : Ada.Streams.Stream_Element_Array))
      return Boolean
   is
      Width, Height : Natural;
   begin
      return
        (if PNG_Header (Data, Width, Height) then PNG.Turn (Data, Turns, Put) else JPEG.Turn (Data, Turns, Put));
   end Turn;

end Files.Images.Turning;
