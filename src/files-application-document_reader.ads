with Files.Document_Text;
with Files.Documents;

--  A paged preview's pages and text, read off the UI thread: one request of
--  each for each window, as Preview_Decoder's images. Stamp is the file's
--  revision, so what was read of an older one is never handed out.
package Files.Application.Document_Reader is

   --  Ask for a page drawn as large as a box holds (Files.Documents.Draw_Page).
   --
   --  @param Owner The window asking.
   --  @param Path The document.
   --  @param Stamp Its revision.
   --  @param Page The page.
   --  @param Width The box's width; 0 for the page's own size.
   --  @param Height The box's height; 0 as Width.
   --  @param Part What to draw of it instead, when it is a part.
   --  @param Drawn The page, when Ready.
   --  @param Ready Whether it is in. Asked for on the first call, it comes
   --    with a later one.
   procedure Poll_Page
     (Owner  : Window_Key;
      Path   : String;
      Stamp  : String;
      Page   : Positive;
      Width  : Natural;
      Height : Natural;
      Part   : Files.Document_Text.Page_Part;
      Drawn  : out Files.Documents.Page_Image;
      Ready  : out Boolean);

   --  Ask for the text of the pages from First_Page on, as many as are read
   --  in a moment (Files.Documents.Read_Text).
   --
   --  @param Owner The window asking.
   --  @param Path The document.
   --  @param Stamp Its revision.
   --  @param First_Page The first page wanted.
   --  @param Text The text, when Ready.
   --  @param Ready As Poll_Page's.
   procedure Poll_Text
     (Owner      : Window_Key;
      Path       : String;
      Stamp      : String;
      First_Page : Positive;
      Text       : out Files.Documents.Text_Read;
      Ready      : out Boolean);

   --  Forget a window's requests, as it closes.
   --
   --  @param Owner The window.
   procedure Release (Owner : Window_Key);

end Files.Application.Document_Reader;
