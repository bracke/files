separate (Files.Application.Windows)
procedure Release_Window_Jobs
  (Model : in out Files.Model.Window_Model;
   Watch : in out Files.Refresh.Watch.Watch_Session) is
begin
   --  The jobs' ends are the controller's (the folder-size measurement
   --  stopped, a paste's progress kept).
   Files.Controller.Release_Jobs (Model);
   Files.Refresh.Watch.Release_Watch (Watch);
end Release_Window_Jobs;
