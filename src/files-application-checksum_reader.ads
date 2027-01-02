with Files.File_System.Checksums;
with Files.Items;

--  The info pane's checksum of a file, read off the UI thread: a large file
--  takes seconds. A worker of its own (Files.Application.Background_Slots),
--  so a long read never holds up a preview; one slot per window. A request
--  names the file's size and modification time as listed beside its path, so
--  a read of the file before it changed is not taken for the changed one's.
package Files.Application.Checksum_Reader is

   --  Ask for Item's checksum for Owner; returns at once.
   --
   --  @param Owner The window asking.
   --  @param Item The file, as listed.
   --  @param Hex_Length How many digits the kind of checksum wanted has.
   procedure Request (Owner : Window_Key; Item : Files.Items.Directory_Item; Hex_Length : Positive);

   --  Owner's checksum of Item, once read.
   --
   --  @param Owner The window asking.
   --  @param Item The file it asked about.
   --  @param Hex_Length The kind asked for.
   --  @param Value The checksum when Ready.
   --  @param Ready True when it was waiting.
   --  @param Asked True when Item, as listed now, is asked for, being read or ready; False
   --    when the caller must Request it.
   procedure Take
     (Owner : Window_Key;
      Item  : Files.Items.Directory_Item;
      Hex_Length : Positive;
      Value : out Files.File_System.Checksums.Checksum;
      Ready : out Boolean;
      Asked : out Boolean);

   --  Forget Owner's request: called when its window goes.
   --
   --  @param Owner The window going away.
   procedure Release (Owner : Window_Key);

end Files.Application.Checksum_Reader;
