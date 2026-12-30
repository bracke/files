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

   --  Get a selected document ready for its preview: open it and draw a page
   --  of it, once it stayed selected for a moment. Asked for on every poll;
   --  done once.
   --
   --  @param Owner The window it is selected in.
   --  @param Path The document.
   --  @param Stamp The file's revision.
   --  @param Page The page its preview would open with.
   procedure Get_Ready (Owner : Window_Key; Path : String; Stamp : String; Page : Positive);

   --  Owner has no document selected: what was got ready for it is closed.
   --
   --  @param Owner The window.
   procedure Forget_Selected (Owner : Window_Key);

   --  Owner shows no document's preview: the one it kept open is closed.
   --
   --  @param Owner The window.
   procedure Forget_Shown (Owner : Window_Key);

   --  Forget a window's requests, as it closes.
   --
   --  @param Owner The window.
   procedure Release (Owner : Window_Key);

end Files.Application.Document_Reader;
