with Files.Controller;
with Files.Input_Actions;
with Files.Jobs.Process;
with Files.Model.Jobs;
with Files.Model.Pasting;
with Files.Model.Testing;
with Files.Operation_Results;
with Files.Operations.Paste;
with Files_Suite.Support.Guards;
with Files_Suite.Support.Models;
with Files_Suite.Support.Timing;
with Guikit.Input;
separate (Files_Suite.Transfer)
   --  A paste told to wait copies nothing more until it is told to go on, and
   --  can be cancelled while it waits; one asked for meanwhile begins after it.
   procedure Test_Paused_And_Waiting_Pastes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings    : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Src_Dir     : constant String := Join (Root, "pause-src");
      Dest_Dir    : constant String := Join (Root, "pause-dest");
      Count       : constant := 4;
      Model       : aliased Files.Model.Window_Model;
      Paste       : Files_Suite.Support.Guards.Paste_Guard (Model'Access);
      pragma Unreferenced (Paste);
      Step        : Files.Operation_Results.Operation_Result;

      function Dest (N : Positive) return String is (Numbered_File (Dest_Dir, N));

      procedure Press_Space is
         Pressed : constant Files.Controller.Controller_Result :=
           Files.Controller.Handle_Key
             (Model, Settings, Guikit.Input.Key_Space, (Kind => Files.Input_Actions.No_Input_Action));
      begin
         Files_Suite.Support.Assert_Equal
           (Pressed.Status, Files.Controller.Controller_Text_Updated, "Space reaches the running job");
      end Press_Space;

      procedure Run_One is
      begin
         Arm_Numbered_Paste (Model, Settings, Src_Dir, Dest_Dir, Count);
         Files.Model.Jobs.Set_Background_Transfers (Model, True);
         for Attempt in Files_Suite.Support.Timing.Polling loop
            Step := Files.Job_Drivers.Foreground.Advance (Model, Settings, 1);
            exit when Files.Model.Testing.Paste_Execution_Done (Model) >= 1;
         end loop;
         Press_Space;
         Assert (Files.Model.Jobs.Foreground_Progress_Of (Model).Paused, "the progress says that it waits");
         for Attempt in 1 .. 20 loop
            Step := Files.Job_Drivers.Foreground.Advance (Model, Settings, 1);
            delay 0.01;
         end loop;
         Assert (Files.Model.Jobs.Foreground_Job_Is_Active (Model) and then not Ada.Directories.Exists (Dest (4)),
                 "nothing more is copied while it waits");
      end Run_One;

      Later : Files.Types.String_Vectors.Vector;
   begin
      --  Paused while its helper copies, the helper is told, and told again
      --  to go on: one file may take minutes, and no next one begins.
      Arm_Numbered_Paste (Model, Settings, Src_Dir, Dest_Dir, Count);
      Files.Model.Jobs.Set_Background_Transfers (Model, True);
      Step := Files.Job_Drivers.Foreground.Advance (Model, Settings, 1);
      declare
         Running : constant Files.Jobs.Process.Session := Files.Model.Pasting.Job (Model);
         Folder  : constant String := Files.Jobs.Process.Path (Running, "");
      begin
         Assert (Files.Jobs.Process.Active (Running), "a helper copies");
         Press_Space;
         Assert (Files.Jobs.Process.Pause_Requested (Folder), "the helper that copies is told to wait");
         Press_Space;
         Assert (not Files.Jobs.Process.Pause_Requested (Folder), "and to go on");
      end;
      Files.Job_Drivers.Foreground.Cancel (Model);
      Step := Files_Suite.Support.Models.Finish_Paste (Model, Settings);

      Run_One;
      Write_Binary_File (Join (Root, "later.txt"), "later");
      Later.Append (To_Unbounded_String (Join (Root, "later.txt")));
      Step := Files.Operations.Paste.Begin_Paste_To (Model, Settings, Later, Dest_Dir);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Jobs.Foreground_Progress_Of (Model).Waiting, 1, "a second paste waits for the first");
      Press_Space;
      for Attempt in Files_Suite.Support.Timing.Polling loop
         Files.Controller.Advance_Foreground_Job (Model, Settings, "", Steps => 8);
         exit when not Files.Model.Jobs.Foreground_Job_Is_Active (Model);
      end loop;
      for N in 1 .. Count loop
         Assert (Ada.Directories.Exists (Dest (N)), "the first paste goes on to its end");
      end loop;
      Assert (File_Has_Bytes (Join (Dest_Dir, "later.txt"), "later"), "the second begins by itself after it");

      --  Cancelled while it waits.
      Run_One;
      Files.Job_Drivers.Foreground.Cancel (Model);
      Step := Files_Suite.Support.Models.Finish_Paste (Model, Settings);
      Files_Suite.Support.Assert_Equal
        (Step.Status, Files.Operation_Results.Operation_Success, "a cancel ends a paste that waits");
      Assert (not Files.Model.Jobs.Is_Paused (Model) and then not Ada.Directories.Exists (Dest (4)),
              "and what it had not copied is not");
   end Test_Paused_And_Waiting_Pastes;
