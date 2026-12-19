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
   --  many lines the panel shows); this only keeps it within the text.
   --
   --  @param Model Window model to change.
   --  @param Lines Lines to move by: positive is down, Integer'First the top.
   procedure Scroll
     (Model : in out Window_Model;
      Lines : Integer);

end Files.Model.Quick_Look;
