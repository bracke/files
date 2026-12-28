with Ada.Containers.Vectors;
with Files.Types;
with Interfaces;

--  A document's text by the page, and where on its page each character is:
--  what a search in a paged preview finds text in and marks it by. Read by
--  Files.Documents, held by the model, and pure of any file.
package Files.Document_Text is

   --  A place is in parts of Whole of the page's width and height, from its
   --  top left corner, so it holds at every size the page is drawn at.
   Whole : constant := 65_535;

   type Page_Box is record
      Left, Top, Right, Bottom : Interfaces.Unsigned_16 := 0;
   end record;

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

end Files.Document_Text;
