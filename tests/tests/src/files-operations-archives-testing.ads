--  Test-only access to Files.Operations.Archives' private hook: holding an
--  archive's extraction or compression where it asks whether its job is
--  cancelled, so a test can cancel it there, in a helper too.
package Files.Operations.Archives.Testing is

   --  Where the work on an archive is held: while zlib extracts it, or
   --  before it is published (the private Archive_Point's values).
   type Hold_Point is (Working, Publishing);

   --  Hold the work on the archive whose leaf name is Archive the first
   --  time it asks at Point whether its job is cancelled: write the file
   --  Reached, then wait (at most a minute) until the job is cancelled, so
   --  the work stops there. For a helper, through FILES_TEST_ARCHIVE_PAUSE,
   --  FILES_TEST_ARCHIVE_PAUSE_AT and FILES_TEST_ARCHIVE_PAUSE_POINT
   --  (Install_From_Environment).
   --
   --  @param Archive The leaf name of the archive to hold.
   --  @param Point Where its work is held.
   --  @param Reached The file written once the work is held.
   procedure Pause_Archive_Until_Cancelled (Archive : String; Point : Hold_Point; Reached : String);

   --  Undo Pause_Archive_Until_Cancelled.
   procedure Stop_Pausing_Archive;

   --  Arm the hold the environment names, for a helper the suite started:
   --  FILES_TEST_ARCHIVE_PAUSE (the file written once held) and
   --  FILES_TEST_ARCHIVE_PAUSE_AT (the archive's leaf name) and
   --  FILES_TEST_ARCHIVE_PAUSE_POINT (a Hold_Point's image, Working
   --  when unset) as Pause_Archive_Until_Cancelled.
   procedure Install_From_Environment;

end Files.Operations.Archives.Testing;
