with Ada.Calendar;
with Ada.Streams;

with Files.Extra_Info;
with Files.Types;

--  What a camera wrote into a photo: when it was taken, with what and how,
--  and where. It is the EXIF block of a JPEG, a PNG or a HEIC file, and a
--  camera's raw file, which is such a block itself.
package Files.Images.Photo_Details is

   --  @field Taken When it was taken, by the camera's own clock;
   --    Files.Types.Unknown_Time when the file does not say.
   --  @field Photo The camera, how it was set and the place.
   type Details is record
      Taken : Ada.Calendar.Time := Files.Types.Unknown_Time;
      Photo : Files.Extra_Info.Photo_Info;
   end record;

   --  @param Path Image file; only its start is read.
   --  @return What it says; nothing where it does not. Never raises.
   function Read (Path : String) return Details;

private

   --  @param Data The start of a file.
   --  @return What the photo in it says.
   function Details_In (Data : Ada.Streams.Stream_Element_Array) return Details;

end Files.Images.Photo_Details;
