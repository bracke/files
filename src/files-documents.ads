with Files.Document_Text;
with Files.Images;
with Files.Types;
private with Ada.Finalization;
private with Pdflib.Cancellation;
private with Pdflib.Display_Lists;

--  A PDF's pages, as pixels and as text (pdflib, native Ada). A call opens the
--  file for itself and keeps nothing, but for the pages drawn from an
--  Open_Document: the callers read a document off the window's thread, or in
--  a helper. A page is drawn in strips on several processors. A document that cannot be read -- one
--  that is none, is damaged past repair or asks for a password -- gives an
--  empty answer.
package Files.Documents is

   --  Where the standard fonts are that a page is drawn with when the
   --  document does not carry its own (pdflib's URW substitutes, bundled
   --  under share/pdf-fonts): set once at start-up; "" leaves such text out.
   --
   --  @param Path The directory.
   procedure Set_Font_Directory (Path : String);

   --  The longest side a page is drawn to, whatever is asked for.
   Max_Side : constant := 4_096;

   --  A page drawn on white.
   --  @field Image Its pixels; not Available when the page cannot be drawn.
   --  @field Page_Count How many pages the document has; 0 when it cannot be
   --  opened.
   type Page_Image is record
      Image      : Files.Images.Decoded_Image;
      Page_Count : Natural := 0;
   end record;

   --  Draw one page as large as a box holds, or at its own size.
   --
   --  @param Path The document.
   --  @param Page The page, 1 the first.
   --  @param Width The box's width in pixels; 0 for the page's own size, at
   --    96 pixels an inch.
   --  @param Height The box's height in pixels; 0 as Width.
   --  @param Part What to draw of it instead, when it is a part.
   --  @return The page.
   function Draw_Page
     (Path   : String;
      Page   : Positive;
      Width  : Natural;
      Height : Natural;
      Part   : Files.Document_Text.Page_Part := (others => <>)) return Page_Image;

   --  A document kept open between the pages drawn of it, with the last two
   --  laid out: drawing one again, larger or a part of it, does not read it
   --  again. Its file is closed between them, so others may rename or delete
   --  it; one put in its place is read anew. Used by one task at a time, but
   --  for Stop.
   type Open_Document is limited private;

   --  As the function, from a document kept open: Path is opened when
   --  Document is not that file at that revision.
   --
   --  @param Document The document kept.
   --  @param Path The file.
   --  @param Stamp The file's revision.
   --  @param Page The page, 1 the first.
   --  @param Width The box's width in pixels; 0 for the page's own size.
   --  @param Height The box's height in pixels; 0 as Width.
   --  @param Part What to draw of it instead, when it is a part.
   --  @param Drawn The page.
   procedure Draw_Page
     (Document : in out Open_Document;
      Path     : String;
      Stamp    : String;
      Page     : Positive;
      Width    : Natural;
      Height   : Natural;
      Part     : Files.Document_Text.Page_Part;
      Drawn    : out Page_Image);

   --  Whether Document holds an open file.
   --
   --  @param Document The document kept.
   --  @return Whether a page was drawn of it yet.
   function Is_Open (Document : Open_Document) return Boolean;

   --  Give up what is being drawn of Document, from any task: that page comes
   --  out as one that cannot be drawn, as does any until Resume.
   --
   --  @param Document The document kept.
   procedure Stop (Document : in out Open_Document);

   --  Let pages be drawn of Document again after Stop.
   --
   --  @param Document The document kept.
   procedure Resume (Document : in out Open_Document);

   --  The text of some pages in a row.
   --  @field Pages The pages' text, from the first asked for.
   --  @field Page_Count How many pages the document has; 0 when it cannot be
   --  opened.
   type Text_Read is record
      Pages      : Files.Document_Text.Page_Vectors.Vector;
      Page_Count : Natural := 0;
   end record;

   --  Read the text of the pages from First_Page on, one at least, until
   --  the time is up or the document ends.
   --
   --  @param Path The document.
   --  @param First_Page The first page to read.
   --  @param For_Time How long to go on.
   --  @return The pages' text; a page that cannot be read has none.
   function Read_Text (Path : String; First_Page : Positive; For_Time : Duration := 0.25) return Text_Read;

   --  Hand over the text of a document's pages one by one, from the first:
   --  the text alone, without its places, for a search in contents.
   --
   --  @param Path The document.
   --  @param Visit Takes a page's text, one line of UTF-8, empty when the
   --    page has none; False ends the reading.
   --  @param Text The page's text, as Visit takes it.
   --  @param Opened False when the document cannot be read.
   procedure Read_Pages
     (Path   : String;
      Visit  : not null access function (Page : Positive; Text : String) return Boolean;
      Opened : out Boolean);

private

   --  A page laid out, its pictures as fine as Resolution pixels a point need;
   --  0 as fine as they are.
   type Laid_Out_Page is limited record
      List       : Pdflib.Display_Lists.Display_List;
      Page       : Natural := 0;
      Resolution : Long_Float := 0.0;
   end record;

   --  The page shown and the next one, which is drawn ahead.
   type Laid_Out_Pages is array (1 .. 2) of Laid_Out_Page;

   --  The document and what it is read from.
   type Held_Document;
   type Held_Access is access Held_Document;

   type Open_Document is new Ada.Finalization.Limited_Controlled with record
      Held       : Held_Access;
      Path       : Files.Types.UString;
      Stamp      : Files.Types.UString;
      Page_Count : Natural := 0;
      Pages      : Laid_Out_Pages;
      Last       : Positive range 1 .. 2 := 1;
      Stopped    : aliased Pdflib.Cancellation.Token;
   end record;

   overriding procedure Finalize (Document : in out Open_Document);

end Files.Documents;
