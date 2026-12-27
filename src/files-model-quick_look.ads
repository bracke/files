with Files.Quick_Look;
with Guikit.Shared_Bytes;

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

   --  Zoom the preview a step in or out. An image is shown larger, the
   --  part that fits cut from its middle (Pan moves it); the text of a
   --  preview's own window is drawn larger or smaller (Text_Zoom).
   --
   --  @param Model Model to update.
   --  @param Steps Steps in (positive) or out; Integer'First resets to 100.
   procedure Zoom_By (Model : in out Window_Model; Steps : Integer);

   --  @param Model Model to inspect.
   --  @return The preview's zoom in percent; 100 when closed.
   function Zoom (Model : Window_Model) return Positive;

   --  @param Model Model to inspect.
   --  @return The percentage a preview's own window draws its text at: the
   --    zoom while it shows anything but an image, otherwise 100.
   function Text_Zoom (Model : Window_Model) return Positive;

   --  Move the part shown of an image zoomed past 100.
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
   --    still be decoding: Needs_Full_Image).
   function Full_Size (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @return True when an image preview is open: full size applies to it.
   function Shows_Image (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @return True when full size is asked for and the image at its own
   --    size is not here yet: the window decodes it (Set_Full_Image).
   function Needs_Full_Image (Model : Window_Model) return Boolean;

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
   procedure Set_Image
     (Model  : in out Window_Model;
      Path   : String;
      Pixels : Guikit.Shared_Bytes.Bytes;
      Width  : Natural;
      Height : Natural);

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

end Files.Model.Quick_Look;
