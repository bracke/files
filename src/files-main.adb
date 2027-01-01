with Guikit.Startup_Report;
with Files.Application;
with Files.Application.Diff_Window;
with Files.Job_Drivers.Helpers;
with Files.Jobs.Context;
with Files.Jobs.Scavenger;
with Files.Jobs.Process;
with Files.Localization;
with Files.Documents;
with Files.Extracting;
with Files.Printing;
with Files.Resources;
with Files.Recovery_CLI;
with Files.Diagnostics;
with Guikit.Errors;
with Guikit.Error_Log;
with Hostkit.Console;
with Hostkit.Fs;
with Hostkit.Process;
with Ada.Command_Line;

procedure Files.Main is
   Failure : constant Ada.Command_Line.Exit_Status := Ada.Command_Line.Failure;
   Status  : Ada.Command_Line.Exit_Status := Ada.Command_Line.Success;

   --  Stop the background workers every exit path stops. One still running
   --  ends the process at once, with Code: Ada task finalization could
   --  otherwise wait without a bound for the coordinator monitor, the
   --  orphan reaper or an off-thread reader still in a read (a folder on a
   --  hung network mount). Recovery is durable and resumes on the next
   --  launch, so only the process helper left running makes the exit a
   --  failure; the reaper or a reader alone ends it with Code.
   procedure Shut_Down_Workers (Code : Ada.Command_Line.Exit_Status) is
      Reaped  : Boolean;
      Stopped : Boolean;
   begin
      Files.Jobs.Scavenger.Shutdown (Reaped);
      Files.Jobs.Context.Shutdown;
      Files.Jobs.Process.Shutdown (Stopped);
      if Files.Application.Ends_At_Once (Reaped, Stopped, Files.Application.Readers_At_Work) then
         Hostkit.Process.End_Now (Integer (if Stopped then Code else Failure));
      end if;
   end Shut_Down_Workers;

   --  The words of the log's event-loop failures, for a process that runs
   --  windows. Not read for a helper process: it runs no event loop, and the
   --  catalogs would take it some 12 MB, the folder watch's for as long as
   --  files is open.
   procedure Read_Log_Texts is
   begin
      Files.Diagnostics.Set_Log_Texts
        (Failed => Files.Localization.Text ("log.event_loop_failed"),
         Quiet  => Files.Localization.Text ("log.event_loop_quiet"));
      Guikit.Startup_Report.Mark ("log_texts_read");
   end Read_Log_Texts;
begin
   --  On Windows Files is linked for the GUI subsystem, so no console window
   --  opens beside it; this gives --help, the recovery commands and errors the
   --  console of the shell it was run from, when there is one. Helper
   --  processes, whose streams are pipes, are left as they are.
   Hostkit.Console.Attach_To_Parent_Console;
   --  Started from a menu, standard error goes nowhere on Windows and macOS:
   --  what goes wrong is also written to the host's log folder, as
   --  files/files.log (made only when there is something to say).
   Guikit.Error_Log.Open (Hostkit.Fs.Log_Directory, "files");
   --  What guikit catches and carries on past is recorded with ours.
   Guikit.Errors.Set_Reporter (Files.Diagnostics.Note'Access);
   Guikit.Startup_Report.Mark ("main_started");
   Files.Localization.Locate_Locale_Data;
   Files.Documents.Set_Font_Directory (Files.Resources.Share_Path ("pdf-fonts"));
   Guikit.Startup_Report.Mark ("locale_data_located");
   --  Each has done what the process was started for, its exit status set.
   if Files.Recovery_CLI.Run_If_Requested
     or else Files.Job_Drivers.Helpers.Run_If_Requested
     or else Files.Printing.Run_If_Requested
     or else Files.Extracting.Run_If_Requested
   then
      Shut_Down_Workers (Failure);
      return;
   end if;

   Read_Log_Texts;
   if Files.Application.Diff_Window.Run_If_Requested then
      --  The diff window: a process of its own, with no jobs to recover.
      Shut_Down_Workers (Failure);
   else
      Files.Jobs.Scavenger.Set_Report_Label
        (Files.Localization.Text (Files.Jobs.Scavenger.Report_Label_Key));
      Guikit.Startup_Report.Mark ("recovery_checked");
      Files.Jobs.Scavenger.Scavenge;
      Guikit.Startup_Report.Mark ("recovery_started");
      Status := Files.Application.Run;
      --  A normal window close is still a successful exit when only the
      --  reaper is stuck.
      Shut_Down_Workers (Status);
      Ada.Command_Line.Set_Exit_Status (Status);
   end if;
exception
   --  A crash: written to the log, where Files started from a menu can still
   --  be asked what happened, then raised on to end the program.
   when Error : others =>
      Guikit.Error_Log.Write_Exception (Error, Files.Localization.Text ("log.stopped"));
      Shut_Down_Workers (Failure);
      raise;
end Files.Main;
