with Files.Folder_Differences;

--  How two folders differ, found off the UI thread for the prompt that
--  brings one up to date with the other. One worker task compares
--  (Files.Application.Background_Slots), a slot for each window.
package Files.Application.Folder_Reader is

   --  How Left and Right differ, asked for when it was not.
   --
   --  @param Owner The window asking.
   --  @param Left A folder.
   --  @param Right Another.
   --  @param Found How they differ, when Ready.
   --  @param Ready True when an answer was waiting; it is handed out once.
   procedure Poll
     (Owner : Window_Key;
      Left  : String;
      Right : String;
      Found : out Files.Folder_Differences.Comparison;
      Ready : out Boolean);

   --  Forget Owner's request: called when its window goes.
   --
   --  @param Owner The window going away.
   procedure Release (Owner : Window_Key);

end Files.Application.Folder_Reader;
