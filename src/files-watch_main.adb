with Ada.Command_Line;
with Files.Diagnostics;
with Files.Jobs.Context;
with Files.Jobs.Folder_Watch;
with Files.Jobs.Helper_Modes;
with Guikit.Error_Log;
with Hostkit.Fs;

procedure Files.Watch_Main is
   use type Files.Jobs.Helper_Modes.Helper_Mode;
   Found : Boolean := False;
begin
   Guikit.Error_Log.Open (Hostkit.Fs.Log_Directory, "files");
   if Ada.Command_Line.Argument_Count /= 2
     or else Files.Jobs.Helper_Modes.Mode_Of (Ada.Command_Line.Argument (1), Found) /= Files.Jobs.Helper_Modes.Watch
     or else not Found
     or else not Files.Jobs.Folder_Watch.Run_Helper (Ada.Command_Line.Argument (2))
   then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
   Files.Jobs.Context.Shutdown;
exception
   when Error : others =>
      Files.Diagnostics.Note (Error, "Files.Watch_Main");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
end Files.Watch_Main;
