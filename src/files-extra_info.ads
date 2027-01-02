with Ada.Strings.Unbounded;

with Files.Types;

--  The extra line the info pane shows for an item -- a folder's item count, a
--  document's pages, a text file's lines and encoding, a link's target -- as
--  data. File_System reads it, the model keeps it, the job records carry it,
--  and only the renderer turns it into words; no field is ever split out of a
--  string again (a target or a name may hold any character).
package Files.Extra_Info is

   type Kind is
     (None,
      Directory_Count,
      --  Count direct items; Capped when the count stopped at its limit.
      Executable_Format,
      --  Value: elf, pe, script or unknown.
      Symlink_Target,
      --  Value: the target as stored.
      Text_Lines,
      --  Subject: text, markdown, source.ada, source.json or source.xml;
      --  Count lines; Value the encoding (ascii, utf8, binary ...).
      Image_Dimensions,
      --  Width and Height in pixels.
      Document_Kind,
      --  Value: the document family (pdf).
      Pdf_Pages,
      --  Count page markers.
      Archive_Format,
      --  Value: tar or gzip.
      Archive_Entries,
      --  Subject: zip; Count entries.
      Office_Entries,
      --  Subject: docx or xlsx; Count package entries.
      Media_Kind);
      --  Value: audio or video.

   --  What a photo says of its camera, how that was set and where it was.
   --  A field nothing is known of is empty or 0.
   --  @field Camera The maker and the model.
   --  @field Lens The lens.
   --  @field Exposure How long it was exposed, in millionths of a second.
   --  @field Aperture The f-number, in hundredths.
   --  @field Sensitivity The ISO speed.
   --  @field Focal_Length In tenths of a millimetre.
   --  @field Located Whether the place is known.
   --  @field Latitude In millionths of a degree, below 0 in the south.
   --  @field Longitude In millionths of a degree, below 0 in the west.
   type Photo_Info is record
      Camera       : Files.Types.UString;
      Lens         : Files.Types.UString;
      Exposure     : Long_Long_Integer := 0;
      Aperture     : Natural := 0;
      Sensitivity  : Natural := 0;
      Focal_Length : Natural := 0;
      Located      : Boolean := False;
      Latitude     : Integer := 0;
      Longitude    : Integer := 0;
   end record;

   --  An angle in degrees with five decimals, a metre's worth.
   --
   --  @param Value The angle in millionths of a degree.
   --  @return The text, a point before the decimals in every language.
   function Degrees_Text (Value : Integer) return String;

   --  Where a photo was taken on OpenStreetMap, marked.
   --
   --  @param Photo The photo's details.
   --  @return The page's address; "" when the place is not known.
   function Map_Address (Photo : Photo_Info) return String is
     (if not Photo.Located then ""
      else "https://www.openstreetmap.org/?mlat=" & Degrees_Text (Photo.Latitude)
           & "&mlon=" & Degrees_Text (Photo.Longitude)
           & "#map=16/" & Degrees_Text (Photo.Latitude) & "/" & Degrees_Text (Photo.Longitude));

   type Info is record
      Of_Kind : Kind := None;
      Count   : Natural := 0;
      Capped  : Boolean := False;
      Subject : Files.Types.UString;
      Value   : Files.Types.UString;
      Width   : Natural := 0;
      Height  : Natural := 0;
      --  A picture's alone, beside whatever its kind says.
      Photo   : Photo_Info;
   end record;

   No_Info : constant Info := (others => <>);

   --  An Info of Of_Kind with the fields that kind uses.
   --
   --  @param Of_Kind What the line says.
   --  @param Subject The kind's subject (see Kind).
   --  @param Value The kind's value (see Kind).
   --  @param Count The kind's count (see Kind).
   --  @param Capped Whether the count stopped at its limit.
   --  @param Width An image's width in pixels.
   --  @param Height An image's height in pixels.
   --  @return The extra info.
   function Make
     (Of_Kind : Kind;
      Subject : String := "";
      Value   : String := "";
      Count   : Natural := 0;
      Capped  : Boolean := False;
      Width   : Natural := 0;
      Height  : Natural := 0)
      return Info is
     (Of_Kind => Of_Kind,
      Count   => Count,
      Capped  => Capped,
      Subject => Ada.Strings.Unbounded.To_Unbounded_String (Subject),
      Value   => Ada.Strings.Unbounded.To_Unbounded_String (Value),
      Width   => Width,
      Height  => Height,
      others  => <>);

end Files.Extra_Info;
