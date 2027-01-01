with Files.File_System.Readable_Text;
with Files.File_System_Types;

--  The text a previewed file holds packed -- a book's, a document's, an
--  archive's names -- read off the UI thread. One worker task reads
--  (Files.Application.Background_Slots), a slot for each window; a request
--  names the file's revision as well as its path, as a decode's does
--  (Files.Application.Preview_Decoder).
package Files.Application.Text_Reader is

   --  Owner's text of Path at revision Stamp, asked for when it was not. One
   --  that was read is handed out once; that there is none is said on every
   --  call.
   --
   --  @param Owner The window asking.
   --  @param Path The file it previews.
   --  @param Stamp The file's revision as listed now.
   --  @param Kind What the file is.
   --  @param Text Its text, when Ready; without lines when none can be read.
   --  @param Ready True when an answer was waiting.
   procedure Poll
     (Owner : Window_Key;
      Path  : String;
      Stamp : String;
      Kind  : Files.File_System_Types.Held_Text;
      Text  : out Files.File_System.Readable_Text.Text_Read;
      Ready : out Boolean);

   --  Forget Owner's request: called when its window goes.
   --
   --  @param Owner The window going away.
   procedure Release (Owner : Window_Key);

end Files.Application.Text_Reader;
