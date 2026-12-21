with Files.File_System.Checksums;

--  The info pane's SHA-256 of a file, read off the UI thread: a large file
--  takes seconds. A worker of its own (Files.Application.Background_Slots),
--  so a long read never holds up a preview; one slot per window.
package Files.Application.Checksum_Reader is

   --  Ask for Path's checksum for Owner; returns at once.
   --
   --  @param Owner The window asking.
   --  @param Path The file.
   procedure Request (Owner : Window_Key; Path : String);

   --  Owner's checksum of Path, once read.
   --
   --  @param Owner The window asking.
   --  @param Path The file it asked about.
   --  @param Value The checksum when Ready.
   --  @param Ready True when it was waiting.
   --  @param Asked True when Path is asked for, being read or ready; False
   --    when the caller must Request it.
   procedure Take
     (Owner : Window_Key;
      Path  : String;
      Value : out Files.File_System.Checksums.Checksum;
      Ready : out Boolean;
      Asked : out Boolean);

   --  Forget Owner's request: called when its window goes.
   --
   --  @param Owner The window going away.
   procedure Release (Owner : Window_Key);

end Files.Application.Checksum_Reader;
