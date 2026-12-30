with Ada.Containers.Vectors;
with Files.Types;
with Interfaces;

--  A document's text by the page, and where on its page each character is:
--  what a search in a paged preview finds text in and marks it by. Read by
--  Files.Documents, held by the model, and pure of any file.
package Files.Document_Text is

   --  A part of a page to be drawn: pixels of the page drawn at a size.
   --  @field Full_Width How wide the whole page is drawn.
   --  @field Full_Height How high.
   --  @field X The part's left edge.
   --  @field Y Its top edge.
   --  @field Width Its width; 0 for no part but the whole page.
   --  @field Height Its height.
   type Page_Part is record
      Full_Width, Full_Height : Natural := 0;
      X, Y, Width, Height     : Natural := 0;
   end record;

   --  A place is in parts of Whole of the page's width and height, from its
   --  top left corner, so it holds at every size the page is drawn at.
   Whole : constant := 65_535;

   type Page_Box is record
      Left, Top, Right, Bottom : Interfaces.Unsigned_16 := 0;
   end record;

   --  Where a place is on a page drawn Side pixels long that way.
   --
   --  @param Place The place, in parts of Whole.
   --  @param Side The page's width or height as drawn.
   --  @return The pixel.
   function Pixel_Of (Place : Interfaces.Unsigned_16; Side : Natural) return Natural is
     (Natural (Long_Long_Integer (Place) * Long_Long_Integer (Side) / Whole));

   package Box_Vectors is new Ada.Containers.Vectors (Positive, Page_Box);

   --  A page's text in reading order, as one line of UTF-8: a line's end is a
   --  space. Boxes holds the place of each of its characters, all 0 for one
   --  that is nowhere (a space the reading put in).
   type Page_Text is record
      Text  : Files.Types.UString;
      Boxes : Box_Vectors.Vector;
   end record;

   package Page_Vectors is new Ada.Containers.Vectors (Positive, Page_Text);

   --  Where a piece of a page's text is: one box for each line it is on.
   --
   --  @param Page The page's text.
   --  @param First The piece's first byte.
   --  @param Last Its last byte.
   --  @return The boxes, in reading order.
   function Boxes_Of (Page : Page_Text; First : Positive; Last : Natural) return Box_Vectors.Vector;

   --  The place in a page's text a pointer is at: between the two characters
   --  it is nearest, on the line it is nearest.
   --
   --  @param Page The page's text.
   --  @param X The pointer, in parts of Whole from the page's left edge.
   --  @param Y The pointer, in parts of Whole from its top edge.
   --  @return The byte after the place; 1 for a page without text.
   function Place_At (Page : Page_Text; X, Y : Natural) return Positive;

   --  The line on the page a place is on.
   --
   --  @param Page The page's text.
   --  @param Byte The place, as Place_At gives it.
   --  @param First The line's first byte.
   --  @param Last Its last byte, below First when there is no text.
   procedure Line_At (Page : Page_Text; Byte : Positive; First : out Positive; Last : out Natural);

   --  A piece of a page's text to be copied: with a line break where it goes
   --  on to another line on the page.
   --
   --  @param Page The page's text.
   --  @param First The piece's first byte.
   --  @param Last Its last byte.
   --  @param Line_Break What to put between two lines.
   --  @return The text.
   function Copied (Page : Page_Text; First : Positive; Last : Natural; Line_Break : String) return String;

end Files.Document_Text;
