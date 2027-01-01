with Ada.Streams;
with Files.Types;

--  Raster images decoded to RGBA pixels, from a file (Quick Look and the
--  thumbnail writers) or from bytes in memory (colour emoji inside a font).
--  The thumbnail writers read plain-text Netpbm (Files.Images.Netpbm)
--  themselves; Decode_Image_To_Pixels (Quick Look, and the thumbnails of
--  every other format) and Decode_Image_Bytes hand every format to imagelib -- PNG, JPEG, GIF, BMP, ICO, PNM, XPM,
--  TIFF, WebP and SVG, in Ada, with no C library.
package Files.Images is

   --  The largest source that is decoded: a side, and a pixel count.
   Max_Source_Side   : constant := 4096;
   Max_Source_Pixels : constant := 4_194_304;

   --  The largest source a file decode accepts. A file is decoded scaled
   --  to Max_Decoded_Side, so camera photos far past Max_Source_Side must
   --  still pass; the bound only refuses a header that would make the
   --  loader allocate an absurd full-size buffer (about 256 MiB at most).
   Max_File_Source_Side   : constant := 32_768;
   Max_File_Source_Pixels : constant := 67_108_864;

   --  The longest side an image held in memory (a colour emoji inside a
   --  font) may declare. Image_Bytes_Extent refuses a longer side together
   --  with a count past Max_Source_Pixels; a file decode does not use it.
   Max_Memory_Source_Side : constant := 16_384;

   --  The longest side a decode is scaled to.
   Max_Decoded_Side : constant Positive := 2_048;

   --  The Max_Size that asks a file decode for the image at its own size (an
   --  SVG at its declared one), whatever its sides within the source bounds.
   Own_Size : constant := 0;

   --  The 8-byte signature a PNG file starts with.
   PNG_Magic : constant Ada.Streams.Stream_Element_Array (1 .. 8) :=
     --  89 'P' 'N' 'G' CR LF 1A LF
     [16#89#, 16#50#, 16#4E#, 16#47#, 16#0D#, 16#0A#, 16#1A#, 16#0A#];

   --  Whether Data starts as a PNG must: the signature, then the IHDR chunk
   --  (length 13) first. The width and height are what IHDR declares,
   --  unchecked against any bound.
   --
   --  @param Data The file's first bytes; 24 are enough.
   --  @param Width The declared width when True.
   --  @param Height The declared height when True.
   --  @return True when Data starts as a PNG.
   function PNG_Header
     (Data   : Ada.Streams.Stream_Element_Array;
      Width  : out Natural;
      Height : out Natural)
      return Boolean;

   generic
      with procedure Read
        (Data : out Ada.Streams.Stream_Element_Array;
         Last : out Ada.Streams.Stream_Element_Offset);
      with function Skip (Count : Natural) return Boolean;
   --  Whether a file reads as a JPEG and what size its first frame
   --  declares: the start-of-image marker, then the marker segments walked
   --  to the first start-of-frame (SOF0 .. SOF15 but DHT, JPG and DAC),
   --  whose height and width are the declared size, unchecked against any
   --  bound. The walk stops at the end of the image or the start of its
   --  scan. Read and Skip are the caller's file, so the caller keeps its
   --  own I/O and bound: Read fills Data from where the walk is, Last below
   --  Data'Last where no more may be read; Skip moves past Count bytes and
   --  says whether it could.
   --
   --  @param Width The declared width when True.
   --  @param Height The declared height when True.
   --  @return True when a start-of-frame segment was read whole.
   function JPEG_Header
     (Width  : out Natural;
      Height : out Natural)
      return Boolean;

   --  A decoded raster image: RGBA bytes (row-major, 4 bytes/pixel, from
   --  Pixels.First_Index) -- the one raster layout the decoders produce and
   --  the thumbnail writer reads. Decode_Image_To_Pixels scales it to fit a
   --  target box (aspect ratio kept); Decode_Image_Bytes keeps the source
   --  size. Available is False when the image could not be decoded;
   --  Extent_Refused says its header declared more pixels than a file
   --  decode accepts, so no decoder allocated them. Source_Width and
   --  Source_Height are the image's own size as a file decode found it,
   --  before any scaling and turned upright as the pixels are; 0 when unknown.
   type Decoded_Image is record
      Available : Boolean := False;
      Width     : Natural := 0;
      Height    : Natural := 0;
      Pixels    : Files.Types.Byte_Vectors.Vector;
      Extent_Refused : Boolean := False;
      Source_Width   : Natural := 0;
      Source_Height  : Natural := 0;
   end record;

   --  The pixel dimensions an encoded image declares, without decoding it.
   --
   --  For PNG this reads IHDR, which is at a fixed offset, so a caller can size a
   --  buffer before paying for a decode. Available is False when the bytes are
   --  not an image this can measure.
   --
   --  @param Data Encoded image bytes.
   --  @param Width Image width when Available.
   --  @param Height Image height when Available.
   --  @return True when the dimensions were read.
   function Image_Bytes_Extent
     (Data   : Ada.Streams.Stream_Element_Array;
      Width  : out Natural;
      Height : out Natural)
      return Boolean;

   --  The size in pixels the image file at Path declares, turned upright as it
   --  is shown, without decoding it. Any format a decode takes; never raises.
   --
   --  @param Path Image file.
   --  @param Width Its width; 0 when the file does not say.
   --  @param Height Its height; 0 when the file does not say.
   procedure File_Extent
     (Path   : String;
      Width  : out Natural;
      Height : out Natural);

   --  Decode an encoded image held in memory rather than in a file.
   --
   --  The case this exists for is a picture inside a font: colour emoji glyphs
   --  are PNGs in the font file, and Textrender hands out their bytes rather than
   --  decoding them itself. Pixels come back four bytes each in R, G, B, A order,
   --  which is what an RGBA atlas wants, whatever channel count the source had.
   --
   --  @param Data Encoded image bytes.
   --  @return Decoded image; Available is False when the bytes could not be read.
   function Decode_Image_Bytes
     (Data : Ada.Streams.Stream_Element_Array)
      return Decoded_Image;

   --  Decode an image file directly to RGBA pixels, scaled to fit within
   --  Max_Size x Max_Size while preserving aspect ratio. Used for the Quick Look
   --  image preview so it renders from the original rather than the small
   --  thumbnail. Returns Available => False when decoding is unavailable.
   --  An image file declaring more than Max_File_Source_Side on a side or
   --  Max_File_Source_Pixels in all is refused from its header before it is
   --  decoded: a PNG from its IHDR before the file is read on, any other
   --  format by imagelib's header check, before anything is allocated for it.
   --
   --  @param Path Image file to decode.
   --  @param Max_Size Longest-side bound in pixels for the decoded result, at
   --    most Max_Decoded_Side; Own_Size for the image unscaled.
   --  @return The decoded RGBA image, or Available => False on failure.
   function Decode_Image_To_Pixels
     (Path     : String;
      Max_Size : Natural)
      return Decoded_Image;

   --  Decode_Image_To_Pixels of a file's bytes held in memory, as a picture
   --  inside another file is: the same formats, bounds and scaling.
   --
   --  @param Data The encoded image.
   --  @param Max_Size Longest side of the target box, or Own_Size.
   --  @return The image; not available when it cannot be decoded.
   function Decode_Image_Data
     (Data     : Ada.Streams.Stream_Element_Array;
      Max_Size : Natural)
      return Decoded_Image;

private

   --  The big-endian 32-bit value at Data (First .. First + 3), as image
   --  formats store sizes and lengths. A value past Natural'Last (the high
   --  bit set, which only a crafted file has) comes back as Natural'Last, so
   --  a caller's bound refuses it rather than the arithmetic raising.
   --
   --  @param Data Bytes holding the value.
   --  @param First Index of its most significant byte.
   --  @return The value, clamped to Natural'Last.
   function U32_BE
     (Data  : Ada.Streams.Stream_Element_Array;
      First : Ada.Streams.Stream_Element_Offset)
      return Natural;

   --  The big-endian 16-bit value at Data (First .. First + 1), as JPEG
   --  stores segment lengths and sizes.
   --
   --  @param Data Bytes holding the value.
   --  @param First Index of its most significant byte.
   --  @return The value.
   function U16_BE
     (Data  : Ada.Streams.Stream_Element_Array;
      First : Ada.Streams.Stream_Element_Offset)
      return Natural;

   --  Whether a declared extent is one a file decode accepts.
   --
   --  @param Width The declared width.
   --  @param Height The declared height.
   --  @return True within Max_File_Source_Side and Max_File_Source_Pixels.
   function Within_Source_Bounds (Width, Height : Natural) return Boolean is
     (Width > 0 and then Height > 0
      and then Width <= Max_File_Source_Side and then Height <= Max_File_Source_Side
      and then Width <= Max_File_Source_Pixels / Height);

end Files.Images;
