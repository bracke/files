with Files.Images.Turning;

--  A picture file turned by quarters in its place, losing nothing
--  (Files.Images.Turning).
package Files.File_System.Picture_Turning is

   --  Replace the picture at Path by itself turned: written beside it first,
   --  and given its mode, owner and attributes, so it is never half written
   --  and a failure leaves it as it was. Through a link, the file it leads to
   --  is turned.
   --
   --  @param Path The picture.
   --  @param Turns Quarter turns clockwise.
   --  @param Expected The identity the entry at Path must have
   --    (Files.File_Identities.Token), or "" for any.
   --  @param Identity Its identity afterwards, when it was turned.
   --  @return Success, or the error key saying that it is no picture that can
   --    be turned, or that it could not be written.
   function Turn_Picture
     (Path     : String;
      Turns    : Files.Images.Turning.Quarter_Turns;
      Expected : String;
      Identity : out UString)
      return Mutation_Result;

end Files.File_System.Picture_Turning;
