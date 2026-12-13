with Files.Application;
with Files.Job_Drivers.Helpers;
with Files.Jobs.Context;
with Files.Jobs.Scavenger;
with Files.Jobs.Process;
with Files.Localization;
with Files.Recovery_CLI;
with Files.Diagnostics;
with Guikit.Errors;
with Hostkit.Console;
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
begin
   --  On Windows Files is linked for the GUI subsystem, so no console window
   --  opens beside it; this gives --help, the recovery commands and errors the
   --  console of the shell it was run from, when there is one. Helper
   --  processes, whose streams are pipes, are left as they are.
   Hostkit.Console.Attach_To_Parent_Console;
   --  What guikit catches and carries on past is recorded with ours.
   Guikit.Errors.Set_Reporter (Files.Diagnostics.Note'Access);
   Files.Localization.Locate_Locale_Data;
   if Files.Recovery_CLI.Run_If_Requested then
      Shut_Down_Workers (Failure);
   elsif Files.Job_Drivers.Helpers.Run_If_Requested then
      Shut_Down_Workers (Failure);
   else
      Files.Jobs.Scavenger.Set_Report_Label
        (Files.Localization.Text (Files.Jobs.Scavenger.Report_Label_Key));
      Files.Jobs.Scavenger.Scavenge;
      Status := Files.Application.Run;
      --  A normal window close is still a successful exit when only the
      --  reaper is stuck.
      Shut_Down_Workers (Status);
      Ada.Command_Line.Set_Exit_Status (Status);
   end if;
exception
   when others =>
      Shut_Down_Workers (Failure);
      raise;
end Files.Main;
