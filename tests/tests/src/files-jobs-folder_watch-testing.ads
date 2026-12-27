--  Test-only access to the watch helper's marker.
package Files.Jobs.Folder_Watch.Testing is

   --  Attempt to publish one native-watch notification marker.
   --  @param Directory Watch transport directory receiving the marker.
   --  @return True only when the marker was atomically published.
   function Post_Notification (Directory : String) return Boolean;

end Files.Jobs.Folder_Watch.Testing;
