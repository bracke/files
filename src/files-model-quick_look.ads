with Ada.Real_Time;

with Files.Document_Text;
with Files.Quick_Look;
with Guikit.Text_Preview;
with Guikit.Shared_Bytes;
with Guikit.Text_Lines;

--  The Quick Look overlay: the item it previews and the content prepared
--  for it.
package Files.Model.Quick_Look is

   --  Open the Quick Look overlay with prepared preview content, capturing the
   --  currently selected item's path as the previewed identity.
   --
   --  @param Model Model to update.
   --  @param Content Prepared preview content the overlay renders.
   procedure Open
     (Model   : in out Window_Model;
      Content : Files.Quick_Look.Quick_Look_Content);

   --  Move the open preview of Source into Target, made the preview's own
   --  window: Target takes Source's listing, with the previewed item
   --  selected, so the keys that flip through the files still do; the
   --  panel is all of the window. Source's preview closes.
   --
   --  @param Source The browser window's model, its preview open.
   --  @param Target The preview window's model, set up anew.
   procedure Detach
     (Source : in out Window_Model;
      Target : in out Window_Model);

   --  Ask the window layer for a window showing an extracted text.
   --
   --  @param Model Model to update.
   --  @param Work The work's folder (Files.Extracting); "" asks for none.
   procedure Ask_Text_Window (Model : in out Window_Model; Work : String);

   --  Take what Ask_Text_Window left.
   --
   --  @param Model Model to update.
   --  @return The work's folder, once; then "" until the next.
   function Take_Text_Work (Model : in out Window_Model) return String;

   --  @param Model Model to inspect.
   --  @return True when the window is a preview's own (Detach).
   function Is_Window (Model : Window_Model) return Boolean;

   --  @param Model A preview's own window.
   --  @return True when it has left the folder it was opened from: an
   --    open of a previewed folder.
   function Left_Origin (Model : Window_Model) return Boolean;

   --  Make a preview's own window an ordinary browser window, as when a
   --  folder was opened from it.
   --
   --  @param Model Model to update.
   procedure Become_Browser (Model : in out Window_Model);

   --  How long a slideshow shows each picture.
   Slide_Time : constant Duration := 5.0;

   --  Have the preview go on to the next picture by itself, or no longer.
   --  Closing the preview ends it too.
   --
   --  @param Model Model to update.
   --  @param On Whether it is to.
   procedure Set_Slideshow (Model : in out Window_Model; On : Boolean);

   --  @param Model Model to inspect.
   --  @return True while an open preview goes on by itself.
   function In_Slideshow (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @param Now The time now.
   --  @return True when the picture shown has had its Slide_Time, and is
   --    decoded: a large one is not passed over unseen.
   function Slide_Is_Due (Model : Window_Model; Now : Ada.Real_Time.Time) return Boolean;

   --  Zoom the preview a step in or out. An image is shown larger, the
   --  part that fits cut from its middle (Pan moves it); the text of a
   --  preview's own window is drawn larger or smaller (Text_Zoom).
   --
   --  @param Model Model to update.
   --  @param Steps Steps in (positive) or out; Integer'First resets to 100.
   --  @param Held Keep what is at At_X, At_Y where it is, not the middle.
   --  @param At_X A place in the content box, from its left edge.
   --  @param At_Y From its top edge.
   procedure Zoom_By
     (Model : in out Window_Model;
      Steps : Integer;
      Held  : Boolean := False;
      At_X  : Integer := 0;
      At_Y  : Integer := 0);

   --  Zoom the preview to a percentage, as its bottom bar's slider asks.
   --  Close to the zoom an image has its own size at, it snaps to full
   --  size, the image's sharpest (Toggle_Full_Size); away from it, it
   --  leaves full size.
   --
   --  @param Model Model to update.
   --  @param Percent The zoom, held to Files.Quick_Look.Least_Zoom ..
   --    Most_Zoom.
   --  @param Snap False zooms to just what is asked, as a step from an
   --    image's own size must to leave it.
   procedure Zoom_To (Model : in out Window_Model; Percent : Positive; Snap : Boolean := True);

   --  @param Model Model to inspect.
   --  @return The preview's zoom in percent; 100 when closed.
   function Zoom (Model : Window_Model) return Positive;

   --  @param Model Model to inspect.
   --  @return The zoom as the slider shows it: Zoom, or for an image at full
   --    size the percentage of the fitted image that is.
   function Shown_Zoom (Model : Window_Model) return Positive;

   --  @param Model Model to inspect.
   --  @return The percentage a preview's own window draws its text at: the
   --    zoom while it shows a text, otherwise 100. The window's own text (its
   --    bars) keeps its size.
   function Text_Zoom (Model : Window_Model) return Positive;

   --  Move the part shown of an image at full size or zoomed past 100.
   --
   --  @param Model Model to update.
   --  @param Right Eighths of the part's width to move right (negative: left).
   --  @param Down Eighths of the part's height to move down (negative: up).
   procedure Pan (Model : in out Window_Model; Right : Integer; Down : Integer);

   --  Show the image at full size -- one image pixel to one screen pixel,
   --  scrolled where it is larger than the window -- or fitted again.
   --
   --  @param Model Model to update.
   procedure Toggle_Full_Size (Model : in out Window_Model);

   --  @param Model Model to inspect.
   --  @return True when the preview is set to full size (its image may
   --    still be decoding: Wanted_Image).
   function Full_Size (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @return True when an image preview is open: full size applies to it.
   function Shows_Image (Model : Window_Model) return Boolean;

   --  An image to be decoded for how large it is shown.
   --  @field Wanted Whether one is.
   --  @field Side Its longest side, or Files.Quick_Look.Own_Side for the image
   --    as it is.
   type Image_Wanted is record
      Wanted : Boolean := False;
      Side   : Natural := 0;
   end record;

   --  The decode the image shown is owed, beyond the small one it opens
   --  with: sharp for the box and the zoom, or its own size at full size or
   --  zoomed past what a scaled decode holds. The window makes it
   --  (Set_Image, Set_Full_Image); the pixels there are stand in until then.
   --
   --  @param Model Model to inspect.
   --  @return What to decode; nothing when what there is will do.
   function Wanted_Image (Model : Window_Model) return Image_Wanted;

   --  Whether the text packed in the previewed file is still to be read.
   --
   --  @param Model Model to inspect.
   --  @return True until Set_Held_Text has given it.
   function Wants_Held_Text (Model : Window_Model) return Boolean;

   --  Give the open preview the text packed in its file, if it still shows
   --  Path and wants it. It is shown in place of what is known of the file,
   --  a book's after its cover; without lines nothing changes.
   --
   --  @param Model Model to update.
   --  @param Path The file it was read of.
   --  @param Lines The text.
   --  @param Truncated Whether the file holds more.
   --  @param Entries How many files and folders, of an archive.
   procedure Set_Held_Text
     (Model     : in out Window_Model;
      Path      : String;
      Lines     : Guikit.Text_Lines.List;
      Truncated : Boolean;
      Entries   : Natural);

   --  Whether Turn_Page has anywhere to go: to a document's next page or the
   --  one before, from a book's cover to its text or back.
   --
   --  @param Model Model to inspect.
   --  @param Forward On, else back.
   --  @return True when it has.
   function Can_Turn (Model : Window_Model; Forward : Boolean) return Boolean;

   --  Whether a paged document is previewed, and has been read.
   --
   --  @param Model Window model to inspect.
   --  @return True when it has pages to turn.
   function Shows_Pages (Model : Window_Model) return Boolean;

   --  Turn a document's page, or from a book's cover to its text and back;
   --  nothing past the first or last (Can_Turn).
   --
   --  @param Model Window model to update.
   --  @param Forward The next page, else the one before.
   procedure Turn_Page (Model : in out Window_Model; Forward : Boolean);

   --  A document's page the window is to have drawn: Page, 0 for none,
   --  fitted to Width x Height -- at the preview's zoom, so it is as sharp
   --  at any -- or, both 0, at its own size. Own_Size says it is shown with
   --  scroll bars. Part, when it is one, is all of the page to draw: zoomed
   --  past the size a whole page is drawn at, what is shown of it.
   type Page_Wanted is record
      Page     : Natural := 0;
      Own_Size : Boolean := False;
      Width    : Natural := 0;
      Height   : Natural := 0;
      Part     : Files.Document_Text.Page_Part;
   end record;

   --  The page to draw for what is shown now.
   --
   --  @param Model Window model to inspect.
   --  @return The page; none when it is there, or the box is not measured.
   function Wanted_Page (Model : Window_Model) return Page_Wanted;

   --  The next page, to be drawn before it is turned to, so it is there at
   --  once then.
   --
   --  @param Model Window model to inspect.
   --  @return The page; none while Wanted_Page wants one, on the last page, or
   --    when it is there.
   function Wanted_Ahead (Model : Window_Model) return Page_Wanted;

   --  Install a page drawn. The scroll stays about the same place of a page
   --  drawn at another size.
   --
   --  @param Model Window model to update.
   --  @param Path The document; ignored when another is previewed by now.
   --  @param Wanted What was asked for (Wanted_Page, Wanted_Ahead).
   --  @param Page_Count How many pages the document has; 0 when it cannot be
   --    read, and the preview then shows what is known of the file.
   --  @param Pixels The page's RGBA pixels; none when it cannot be drawn.
   --  @param Width Its width.
   --  @param Height Its height.
   procedure Set_Page
     (Model      : in out Window_Model;
      Path       : String;
      Wanted     : Page_Wanted;
      Page_Count : Natural;
      Pixels     : Guikit.Shared_Bytes.Bytes;
      Width      : Natural;
      Height     : Natural);

   --  The page the document's text is wanted from: the page shown, for what
   --  is selected on it, else the next one a search has not read.
   --
   --  @param Model Window model to inspect.
   --  @return The page; 0 when all that is wanted is read.
   function Wanted_Text (Model : Window_Model) return Natural;

   --  Take in the text of more pages, and search them.
   --
   --  @param Model Window model to update.
   --  @param Path The document; ignored when another is previewed by now.
   --  @param First_Page The first page's number; ignored unless it is wanted.
   --  @param Pages The pages' text; none when it cannot be read.
   procedure Add_Text
     (Model      : in out Window_Model;
      Path       : String;
      First_Page : Positive;
      Pages      : Files.Document_Text.Page_Vectors.Vector);

   --  Begin to select a preview's text, with what the press chose: nothing
   --  yet, a word or a line. The search field gives up the keyboard. Nothing
   --  happens over a preview without text, nor over a page not yet read.
   --
   --  @param Model Window model to update.
   --  @param Spot Where the press was.
   --  @param Unit What it selects by.
   procedure Press_Text
     (Model : in out Window_Model;
      Spot  : Files.Quick_Look.Text_Spot;
      Unit  : Files.Quick_Look.Selection_Unit);

   --  Select from where the press was (Press_Text) up to a place.
   --
   --  @param Model Window model to update.
   --  @param Spot The place.
   procedure Extend_Selection (Model : in out Window_Model; Spot : Files.Quick_Look.Text_Spot);

   --  Select all of a text, or of the document's page shown.
   --
   --  @param Model Window model to update.
   procedure Select_All_Text (Model : in out Window_Model);

   --  Select nothing.
   --
   --  @param Model Window model to update.
   procedure Clear_Selection (Model : in out Window_Model);

   --  @param Model Window model to inspect.
   --  @return True when the preview shows text that can be selected.
   function Has_Text (Model : Window_Model) return Boolean;

   --  @param Model Window model to inspect.
   --  @return True when some of the preview's text is selected.
   function Has_Selection (Model : Window_Model) return Boolean;

   --  @param Model Window model to inspect.
   --  @return What is selected of a text's lines; nothing for a document,
   --    whose page is marked itself.
   function Selected_Lines (Model : Window_Model) return Guikit.Text_Preview.Selection;

   --  @param Model Window model to inspect.
   --  @param Line_Break What to put between two lines.
   --  @return What is selected, as text.
   function Selected_Text (Model : Window_Model; Line_Break : String) return String;

   --  Give the preview its image decoded at its own size, if it still
   --  shows Path.
   --
   --  @param Model Model to update.
   --  @param Path The file it was decoded from.
   --  @param Pixels Its RGBA pixels.
   --  @param Width Its width.
   --  @param Height Its height.
   procedure Set_Full_Image
     (Model  : in out Window_Model;
      Path   : String;
      Pixels : Guikit.Shared_Bytes.Bytes;
      Width  : Natural;
      Height : Natural);

   --  Tell the preview the size of the box its image is drawn in, which
   --  is how much of a full-size image is shown.
   --
   --  @param Model Model to update.
   --  @param Width The content box's width in pixels.
   --  @param Height Its height.
   procedure Set_Box (Model : in out Window_Model; Width : Natural; Height : Natural);

   --  Scroll a full-size image to Position, as its scroll bar's thumb is
   --  dragged; kept within the image.
   --
   --  @param Model Model to update.
   --  @param Across True for the column at the box's left edge, False
   --    for the row at its top.
   --  @param Position The column or row.
   procedure Scroll_Full_To (Model : in out Window_Model; Across : Boolean; Position : Natural);

   --  @param Model Model to inspect.
   --  @return The full-size image's width; 0 unless it is here.
   function Full_Width (Model : Window_Model) return Natural;

   --  @param Model Model to inspect.
   --  @return Its height.
   function Full_Height (Model : Window_Model) return Natural;

   --  @param Model Model to inspect.
   --  @return The column of the full-size image at the box's left edge.
   function Scroll_X (Model : Window_Model) return Natural;

   --  @param Model Model to inspect.
   --  @return The row at the box's top edge.
   function Scroll_Y (Model : Window_Model) return Natural;

   --  @param Model Model to inspect.
   --  @return True when an image is zoomed past 100 and its part cut out:
   --    View_Pixels, View_Width and View_Height are what is shown.
   function Zoomed_In (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @return The part shown of the zoomed image, RGBA; empty unless Zoomed_In.
   function View_Pixels (Model : Window_Model) return Guikit.Shared_Bytes.Bytes;

   --  @param Model Model to inspect.
   --  @return The part's width in pixels.
   function View_Width (Model : Window_Model) return Natural;

   --  @param Model Model to inspect.
   --  @return The part's height in pixels.
   function View_Height (Model : Window_Model) return Natural;

   --  Close the Quick Look overlay and drop its previewed content.
   --
   --  @param Model Model to update.
   procedure Close
     (Model : in out Window_Model);

   --  Give the open preview its decoded image, if it still shows Path.
   --
   --  @param Model Model to update.
   --  @param Path The file the image was decoded from.
   --  @param Pixels Its RGBA pixels.
   --  @param Width Its width.
   --  @param Height Its height.
   --  @param Source_Width The image's width in its file; 0 when unknown.
   --  @param Source_Height Its height there; 0 when unknown.
   --  @param Side The longest side asked for.
   procedure Set_Image
     (Model       : in out Window_Model;
      Path        : String;
      Pixels      : Guikit.Shared_Bytes.Bytes;
      Width       : Natural;
      Height      : Natural;
      Source_Width  : Natural;
      Source_Height : Natural;
      Side          : Natural := 0);

   --  The open preview's file holds no picture of itself (Content.Embedded)
   --  that can be shown: what is known of the file instead.
   --
   --  @param Model Model to update.
   --  @param Path The file; ignored when another is previewed by now.
   procedure Set_No_Picture (Model : in out Window_Model; Path : String);

   --  @param Model Model to inspect.
   --  @return Whether the preview has a window of its own, whose bottom bar
   --    says how many lines its text has, and holds only the text's
   --    beginning, so that they are still to be counted in the file.
   function Wants_Line_Count (Model : Window_Model) return Boolean;

   --  Give the open preview the lines of its whole text, if it still shows
   --  Path and wants them.
   --
   --  @param Model Model to update.
   --  @param Path The file they were counted in.
   --  @param Count How many there are.
   --  @param Capped The count stopped at a limit; there are more.
   procedure Set_Line_Count
     (Model  : in out Window_Model;
      Path   : String;
      Count  : Natural;
      Capped : Boolean);

   --  Toggle the Quick Look overlay. When opening, the previewed content is a
   --  metadata-only info card derived from the selected item without any
   --  filesystem read; when closing, the previewed content is dropped.
   --
   --  @param Model Model to update.
   procedure Toggle
     (Model : in out Window_Model);

   --  Return whether the Quick Look overlay is open.
   --
   --  @param Model Model to inspect.
   --  @return True when Quick Look is active.
   function Is_Open
     (Model : Window_Model)
      return Boolean;

   --  Return the full path of the item Quick Look is previewing.
   --
   --  @param Model Model to inspect.
   --  @return Previewed item full path, or an empty string when closed.
   function Path
     (Model : Window_Model)
      return String;

   --  Return the prepared Quick Look preview content.
   --
   --  @param Model Model to inspect.
   --  @return Preview content; its kind is Info_Content when closed.
   function Content_Of
     (Model : Window_Model)
      return Files.Quick_Look.Quick_Look_Content;

   --  How far the previewed text is scrolled.
   --
   --  @param Model Window model to read.
   --  @return Text lines above the first one shown; 0 when closed.
   function Scroll_Lines
     (Model : Window_Model)
      return Natural;

   --  Note how the text preview is laid out, as the window measured it
   --  before a key is fired.
   --
   --  @param Model Window model to update.
   --  @param Max_Scroll The greatest scroll offset in rows; 0 when all fits.
   --  @param Page_Rows Rows of text the panel shows.
   procedure Set_Text_Metrics
     (Model      : in out Window_Model;
      Max_Scroll : Natural;
      Page_Rows  : Natural);

   --  Whether the open preview has more text than its panel shows, as last
   --  measured.
   --
   --  @param Model Window model to read.
   --  @return True when the keys that page have text to page through.
   function Scrolls
     (Model : Window_Model)
      return Boolean;

   --  A paging key's move over the previewed text.
   type Page_Move is (To_Top, To_End, Page_Up, Page_Down);

   --  Page through the previewed text, within what was last measured: a
   --  page is the panel's rows less one, so a row carries over.
   --
   --  @param Model Window model to change.
   --  @param Move Which way, how far.
   procedure Scroll_Page
     (Model : in out Window_Model;
      Move  : Page_Move);

   --  Scroll the previewed text. The view bounds the step (it knows how
   --  many rows the text wraps to and the panel shows); this only keeps it
   --  within as many as the text could wrap to.
   --
   --  @param Model Window model to change.
   --  @param Lines Rows to move by: positive is down, Integer'First the top.
   procedure Scroll
     (Model : in out Window_Model;
      Lines : Integer);

   --  Whether the preview's text can be searched: a text preview in a window
   --  of its own, whose toolbar has the search field.
   --
   --  @param Model Window model to inspect.
   --  @return True when it can.
   function Is_Searchable (Model : Window_Model) return Boolean;

   --  Give the search field the keyboard; nothing without one.
   --
   --  @param Model Window model to update.
   procedure Focus_Search (Model : in out Window_Model);

   --  Whether there is a search to end: its field has the keyboard or text.
   --
   --  @param Model Window model to inspect.
   --  @return True when End_Search changes something shown.
   function Search_Is_Active (Model : Window_Model) return Boolean;

   --  Empty the search field and take the keyboard from it.
   --
   --  @param Model Window model to update.
   procedure End_Search (Model : in out Window_Model);

   --  What is searched for.
   --
   --  @param Model Window model to inspect.
   --  @return The field's text.
   function Search_Text (Model : Window_Model) return String;

   --  Search for Text from now on, from the match shown: that place while it
   --  still matches, else the next that does.
   --
   --  @param Model Window model to update.
   --  @param Text The field's new text, its caret put at the end.
   procedure Set_Search_Text (Model : in out Window_Model; Text : String);

   --  @param Model Window model to inspect.
   --  @return Whether the search field's text is a regular expression.
   function Searches_Pattern (Model : Window_Model) return Boolean;

   --  Take the search field's text for a regular expression, or for words as
   --  they are, and search again; nothing without a text to search.
   --
   --  @param Model Window model to update.
   --  @param On Whether it is an expression.
   procedure Set_Search_Pattern (Model : in out Window_Model; On : Boolean);

   --  Show the next match, or the one before; past the last comes the first.
   --
   --  @param Model Window model to update.
   --  @param Forward False for the one before.
   procedure Step_Search (Model : in out Window_Model; Forward : Boolean);

   --  Where the text was found.
   --
   --  @param Model Window model to inspect.
   --  @return The matches, top to bottom; none without a text preview.
   function Matches (Model : Window_Model) return Guikit.Text_Preview.Match_Vectors.Vector;

   --  The match shown.
   --
   --  @param Model Window model to inspect.
   --  @return Its index in Matches; 0 when there is none.
   function Current_Match (Model : Window_Model) return Natural;

   --  Whether there may be more than was found: a document is still being
   --  read for the search, or an expression took too long.
   --
   --  @param Model Window model to inspect.
   --  @return True until everything is searched.
   function Search_Goes_On (Model : Window_Model) return Boolean;

   --  Whether the window has yet to scroll to the match shown.
   --
   --  @param Model Window model to inspect.
   --  @return True until Reveal_Match.
   function Match_Is_Unrevealed (Model : Window_Model) return Boolean;

   --  Scroll the text so the match shown is in the panel, and not at all when
   --  it is already.
   --
   --  @param Model Window model to update.
   --  @param Row The text row it begins on; 0 when it has none.
   --  @param Page_Rows Rows of text the panel shows.
   --  @param Max_Scroll The greatest scroll offset in rows.
   procedure Reveal_Match
     (Model      : in out Window_Model;
      Row        : Natural;
      Page_Rows  : Natural;
      Max_Scroll : Natural);

end Files.Model.Quick_Look;
