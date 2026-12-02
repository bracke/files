separate (Files.Application.Windows)
procedure Release_Window_Jobs
  (Model : in out Files.Model.Window_Model;
   Watch : in out Files.Refresh.Watch.Watch_Session) is
begin
   Files.Application.Window_Polls.Cancel_Folder_Scan (Model);
   --  The jobs' ends are the controller's (a paste's progress kept).
   Files.Controller.Release_Jobs (Model);
   Files.Refresh.Watch.Release_Watch (Watch);
end Release_Window_Jobs;
