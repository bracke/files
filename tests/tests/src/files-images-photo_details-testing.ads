--  What the suite reaches of Files.Images.Photo_Details.
package Files.Images.Photo_Details.Testing is

   --  @param Data The start of a file.
   --  @return What the photo in it says.
   function Details_In (Data : Ada.Streams.Stream_Element_Array) return Details;

end Files.Images.Photo_Details.Testing;
