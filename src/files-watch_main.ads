--  files-watch: the folder watch's helper as a program of its own, which a
--  window starts instead of files itself (Files.Jobs.Helper_Modes.
--  Start_Helper). It runs as long as the window does, and linking the jobs
--  layer alone keeps it small; check_all's Check_Job_Layer holds it to that.
procedure Files.Watch_Main;
