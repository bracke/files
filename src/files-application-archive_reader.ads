with Files.Operations.Archives.Listing;

--  What an archive holds, read off the UI thread for the prompt that asks
--  which of it to extract. One worker task reads
--  (Files.Application.Background_Slots), a slot for each window.
package Files.Application.Archive_Reader is

   --  The names in Path for Owner, asked for when they were not; handed out
   --  once, unread ones too.
   --
   --  @param Owner The window asking.
   --  @param Path The archive.
   --  @param Found What is in it, when Ready.
   --  @param Ready True when an answer was waiting.
   procedure Poll
     (Owner : Window_Key;
      Path  : String;
      Found : out Files.Operations.Archives.Listing.Entry_Names;
      Ready : out Boolean);

   --  Forget Owner's request: called when its window goes.
   --
   --  @param Owner The window going away.
   procedure Release (Owner : Window_Key);

end Files.Application.Archive_Reader;
