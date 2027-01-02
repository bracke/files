with Ada.Calendar;
with Ada.Streams;

--  When a photo was taken, as its camera wrote it into the file: the EXIF
--  block of a JPEG, a PNG or a HEIC file, and a camera's raw file, which is
--  such a block itself.
package Files.Images.Taken_Dates is

   --  @param Path Image file; only its start is read.
   --  @return When it was taken, by the camera's own clock;
   --    Files.Types.Unknown_Time when the file does not say. Never raises.
   function Taken_At (Path : String) return Ada.Calendar.Time;

private

   --  @param Data The start of a file.
   --  @return When the photo in it was taken, or Files.Types.Unknown_Time.
   function Taken_In (Data : Ada.Streams.Stream_Element_Array) return Ada.Calendar.Time;

end Files.Images.Taken_Dates;
