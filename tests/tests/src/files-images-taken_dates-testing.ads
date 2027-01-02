--  What the suite reaches of Files.Images.Taken_Dates.
package Files.Images.Taken_Dates.Testing is

   --  @param Data The start of a file.
   --  @return When the photo in it was taken, or Files.Types.Unknown_Time.
   function Taken_In (Data : Ada.Streams.Stream_Element_Array) return Ada.Calendar.Time;

end Files.Images.Taken_Dates.Testing;
