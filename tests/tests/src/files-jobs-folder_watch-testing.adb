package body Files.Jobs.Folder_Watch.Testing is

   function Post_Notification (Directory : String) return Boolean is
     (Files.Jobs.Folder_Watch.Post_Notification (Directory));

end Files.Jobs.Folder_Watch.Testing;
