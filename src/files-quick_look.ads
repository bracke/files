with Guikit.Shared_Bytes;
with Guikit.Text_Lines;
with Guikit.Text_Preview;
with Files.Document_Text;
with Files.File_System_Types;
with Files.Items;
with Files.Types;

--  Pure Quick Look content preparation. Given an item's metadata plus a bounded
--  read of its leading bytes, this classifies what the Quick Look overlay should
--  render: a scaled image, the first lines of a text file, or a fallback info
--  card. It performs no filesystem access itself (the caller supplies the capped
--  bytes and the image-classification flag), so the whole seam is unit-testable.
package Files.Quick_Look is
   subtype UString is Files.Types.UString;

   --  What the overlay renders for the previewed item.
   type Content_Kind is
     (Image_Content,
      Text_Content,
      Info_Content);

   --  Cap on the number of text lines carried into the preview: the panel
   --  scrolls through them.
   Max_Preview_Lines : constant := 2000;

   --  The longest side a previewed image is decoded to as it opens: the
   --  large icon tile's bound, quickly there.
   Preview_Side : constant := 512;

   --  The longest side it is decoded to for a larger window or zoom, as long
   --  as any scaled decode is made (Files.Images.Max_Decoded_Side), and the
   --  side that asks for the image as it is (Files.Images.Own_Size).
   Largest_Side : constant := 2_048;
   Own_Side     : constant := 0;

   --  Cap on the number of leading bytes a caller should read for text preview.
   Max_Preview_Bytes : constant := 262_144;

   --  How far a preview zooms out and in, in percent.
   Least_Zoom : constant := 25;
   Most_Zoom  : constant := 800;

   --  Prepared, renderer-ready description of a Quick Look preview. Image_Path
   --  names the source image the renderer decodes for Image_Content; Text_Lines
   --  holds the capped leading lines for Text_Content; the name/type/size/icon
   --  fields back the Info_Content fallback card and the panel header.
   type Quick_Look_Content is record
      Kind           : Content_Kind := Info_Content;
      Name           : UString;
      Filetype       : UString;
      Icon_Id        : UString;
      Size_Available : Boolean := False;
      Size           : Long_Long_Integer := 0;
      Image_Path     : UString;
      Text_Lines     : Guikit.Text_Lines.List;
      Text_Truncated : Boolean := False;
      --  Text_Lines' first line's number in the file: more than 1 where they
      --  are the part around a place far down in it.
      First_Line     : Positive := 1;
      --  All of the text is held, however long it is: an extracted one's.
      Whole          : Boolean := False;
      --  For Image_Content: the original image decoded to RGBA at preview
      --  resolution, filled by the caller after classification (this package is
      --  pure). Empty when decoding was unavailable; the renderer then falls back
      --  to the item's small thumbnail. Shared, so the snapshot rebuilt on
      --  every change does not copy the image.
      Image_Pixels   : Guikit.Shared_Bytes.Bytes;
      Image_Width    : Natural := 0;
      Image_Height   : Natural := 0;
      --  The image's size in its file, which the pixels above may be scaled
      --  down from; 0 while unknown.
      Source_Width   : Natural := 0;
      Source_Height  : Natural := 0;
      --  The lines of the whole text, which Text_Lines may hold only the
      --  first of (Text_Truncated); 0 until they are counted. Lines_Capped:
      --  the count stopped at a limit, and there are more.
      Line_Count     : Natural := 0;
      Lines_Capped   : Boolean := False;
      --  The previewed file's size and modification time as listed, so a
      --  refresh that finds it unchanged keeps the preview it has.
      Source_Stamp   : UString;
      --  A paged document's preview is an image: the page shown, of
      --  Page_Count (0 until the document is read), drawn to fit
      --  Image_Box_Width x Image_Box_Height. Image_Page is the page the
      --  pixels are of; 0 until one is drawn.
      Document         : Boolean := False;
      --  The image is one the file holds of itself (a music file's cover):
      --  its size is not the file's, and without one what is known of the
      --  file is shown instead.
      Embedded         : Boolean := False;
      Page             : Positive := 1;
      Page_Count       : Natural := 0;
      Image_Page       : Natural := 0;
      Image_Box_Width  : Natural := 0;
      Image_Box_Height : Natural := 0;
      --  It has sound, or may have, which its preview plays.
      Sound            : Boolean := False;
      --  It is a film, whose preview plays its pictures too: Sound as well.
      Film             : Boolean := False;
      --  The text packed in it, read off the UI thread: Text_Lines once it
      --  is in (Held_Read), a book's shown after its cover. Entry_Count is
      --  how many files and folders an archive holds.
      Holds            : Files.File_System_Types.Held_Text := Files.File_System_Types.No_Text;
      Held_Read        : Boolean := False;
      Entry_Count      : Natural := 0;
   end record;

   --  A page's width or height, in the parts a Text_Spot counts.
   Page_Whole : constant := Files.Document_Text.Whole;

   --  Where a pointer is over a preview's text: the place in a text's lines,
   --  or, for a document, the point on its page, in parts of
   --  Page_Whole of its width and height from the top left.
   type Text_Spot is record
      Place  : Guikit.Text_Preview.Place;
      Page_X : Natural := 0;
      Page_Y : Natural := 0;
   end record;

   --  What a press on a preview's text selects, and a drag from it goes on
   --  by: a click, a double click, a third.
   type Selection_Unit is (By_Character, By_Word, By_Line);

   --  What a place in an image is marked as (Mark).
   type Mark_Kind is (Match_Mark, Current_Match_Mark, Selection_Mark);

   --  Classify a Quick Look preview from item metadata and a bounded read.
   --
   --  Image items yield Image_Content (carrying Image_Path for the decoder).
   --  Regular, non-binary files with readable bytes yield Text_Content whose
   --  Text_Lines hold the first Max_Preview_Lines lines (Text_Truncated flags a
   --  longer file, by lines or by bytes). Directories, binaries, unreadable, and every other case fall
   --  back to Info_Content. The bytes must already be capped by the caller; this
   --  routine additionally caps the line count and never blocks.
   --
   --  @param Name Item simple name.
   --  @param Filetype Detected filetype identifier.
   --  @param Icon_Id Icon identifier for the info card.
   --  @param Kind Filesystem item kind.
   --  @param Size_Available True when Size holds a known byte count.
   --  @param Size Item size in bytes when known.
   --  @param Is_Image True when the item is classified as a previewable image.
   --  @param Image_Path Full path the renderer decodes for an image preview.
   --  @param Raw_Bytes Bounded leading bytes for text detection and preview.
   --  @param Bytes_Complete False when the file goes on past Raw_Bytes: the
   --    text is then truncated, and its cut-off last line is dropped (or, as
   --    the only line, cut back to a whole UTF-8 character).
   --  @return Prepared preview content.
   function Prepare_Content
     (Name           : String;
      Filetype       : String;
      Icon_Id        : String;
      Kind           : Files.Types.Item_Kind;
      Size_Available : Boolean;
      Size           : Long_Long_Integer;
      Is_Image       : Boolean;
      Image_Path     : String;
      Raw_Bytes      : String;
      Bytes_Complete : Boolean := True)
      return Quick_Look_Content;

   --  The size and modification time of Item as a preview remembers them
   --  (Quick_Look_Content.Source_Stamp): a refresh that lists the item with
   --  the same stamp keeps the preview it has.
   --
   --  @param Item The previewed item.
   --  @return Its stamp.
   function Source_Stamp_Of (Item : Files.Items.Directory_Item) return UString;

   --  Mark a place in an image as a marker pen does, what is dark there
   --  staying dark: the match shown in orange, any other in yellow, what is
   --  selected in blue.
   --
   --  @param Pixels The image, RGBA, four bytes a pixel.
   --  @param Width Its width.
   --  @param Height Its height.
   --  @param Left The place's left edge; what lies outside is left out.
   --  @param Top Its top edge.
   --  @param Right Its right edge.
   --  @param Bottom Its bottom edge.
   --  @param Kind What it is marked as.
   procedure Mark
     (Pixels        : in out Guikit.Shared_Bytes.Byte_Vectors.Vector;
      Width, Height : Natural;
      Left, Top     : Integer;
      Right, Bottom : Integer;
      Kind          : Mark_Kind);

private

   --  Split Raw_Bytes into at most Max_Preview_Lines lines on LF boundaries,
   --  stripping a trailing CR from each line.
   --
   --  @param Raw_Bytes The text.
   --  @param Complete False when it is a prefix of more, so its last line was
   --    cut off: that is dropped, or, when it is the only line, cut back to a
   --    whole character.
   --  @param Lines The lines.
   --  @param Truncated Set when there are more lines than the cap, or more
   --    text (not Complete).
   procedure Split_Lines
     (Raw_Bytes : String;
      Complete  : Boolean;
      Lines     : out Guikit.Text_Lines.List;
      Truncated : out Boolean);

end Files.Quick_Look;
