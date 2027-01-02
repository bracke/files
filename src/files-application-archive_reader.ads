with Files.Operations.Archives.Listing;

--  What an archive holds, read off the UI thread for the prompt that asks
--  which of it to extract; and what a music file says of itself, for the one
--  that asks what of it to change. One worker task reads
--  (Files.Application.Background_Slots), a slot for each window.
package Files.Application.Archive_Reader is

   --  The names in Path for Owner, asked for when they were not; handed out
   --  once, unread ones too.
   --
   --  @param Owner The window asking.
   --  @param Path The archive, or the music file.
   --  @param Is_Song Whether it is a music file: then a text for each
   --    Files.Media_Facts.Sound_Field is found, in their order.
   --  @param Found What is in it, when Ready.
   --  @param Ready True when an answer was waiting.
   procedure Poll
     (Owner   : Window_Key;
      Path    : String;
      Is_Song : Boolean;
      Found   : out Files.Operations.Archives.Listing.Entry_Names;
      Ready   : out Boolean);

   --  Forget Owner's request: called when its window goes.
   --
   --  @param Owner The window going away.
   procedure Release (Owner : Window_Key);

end Files.Application.Archive_Reader;
