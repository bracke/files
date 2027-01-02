package body Files.Images.Taken_Dates.Testing is

   function Taken_In (Data : Ada.Streams.Stream_Element_Array) return Ada.Calendar.Time
     renames Files.Images.Taken_Dates.Taken_In;

end Files.Images.Taken_Dates.Testing;
