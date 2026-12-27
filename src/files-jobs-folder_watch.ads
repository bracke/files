with Ada.Streams;

--  The folder watch's helper process, and the request that starts it. It
--  hears one folder change (natively, or by re-reading its signature itself)
--  and posts a marker its window polls (Files.Refresh.Watch).
--
--  It lives as long as a window shows a folder, so it has a program of its
--  own (Files.Watch_Main), a tenth of files' size in memory; in the jobs
--  layer, that program links nothing above it.
package Files.Jobs.Folder_Watch is

   --  @param Path A folder a window asks to have watched.
   --  @return Whether a request can carry it: absolute, NUL-free and no
   --    longer than a record holds.
   function Path_Is_Consistent (Path : String) return Boolean;

   --  Write the request to watch Path, as the helper reads it.
   --
   --  @param Stream The request file.
   --  @param Path The folder to watch.
   procedure Write_Request
     (Stream : not null access Ada.Streams.Root_Stream_Type'Class;
      Path   : String);

   --  Be the helper of the transport Directory: watch the folder its request
   --  names until the window cancels it or ends.
   --
   --  @param Directory The transport directory the window made.
   --  @return False when Directory is no transport this process may join.
   function Run_Helper (Directory : String) return Boolean;

private

   --  Publish one idempotent watch marker. False leaves the caller responsible
   --  for retrying because the native event has already been consumed.
   function Post_Notification (Directory : String) return Boolean;

end Files.Jobs.Folder_Watch;
