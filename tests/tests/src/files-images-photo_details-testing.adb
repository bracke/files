package body Files.Images.Photo_Details.Testing is

   function Details_In (Data : Ada.Streams.Stream_Element_Array) return Details
     renames Files.Images.Photo_Details.Details_In;

end Files.Images.Photo_Details.Testing;
