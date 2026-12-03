with Ada.Environment_Variables;
with Ada.Streams.Stream_IO;
with Files.Model.Jobs;
with Files.Model.Testing;
with Files.Operation_Results;
with Files_Suite.Support.Guards;
with Files_Suite.Support.Models;
with Files_Suite.Support.Timing;
separate (Files_Suite.Transfer)
   --  The window's paste: Background_Transfers is on, so each action runs in
   --  a helper and a cancel reaches the paste between actions or the helper
   --  mid-copy. Either way the finished actions stay, with an Undo of them
   --  alone, and nothing after the cancel is written.
   procedure Test_Background_Paste_Cancel (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings    : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Src_Dir     : constant String := Join (Root, "bg-cancel-src");
      Dest_Dir    : constant String := Join (Root, "bg-cancel-dest");
      Count       : constant := 4;
      Model       : aliased Files.Model.Window_Model;
      Paste       : Files_Suite.Support.Guards.Paste_Guard (Model'Access);
      pragma Unreferenced (Paste);
      Environment : Files_Suite.Support.Guards.Environment_Guard;
      Step        : Files.Operation_Results.Operation_Result;

      function Src (N : Positive) return String is (Numbered_File (Src_Dir, N));
      function Dest (N : Positive) return String is (Numbered_File (Dest_Dir, N));

      --  Arm the paste in a window that transfers in the background and
      --  drive it until two actions are done, one action a step.
      procedure Run_Two (Large_Third : Boolean) is
      begin
         Arm_Numbered_Paste (Model, Settings, Src_Dir, Dest_Dir, Count);
         if Large_Third then
            declare
               File   : Ada.Streams.Stream_IO.File_Type;
               Buffer : constant Ada.Streams.Stream_Element_Array (1 .. 65_536) := [others => 42];
            begin
               Ada.Streams.Stream_IO.Create (File, Ada.Streams.Stream_IO.Out_File, Src (3));
               for Chunk in 1 .. 128 loop
                  Ada.Streams.Stream_IO.Write (File, Buffer);
               end loop;
               Ada.Streams.Stream_IO.Close (File);
            end;
         end if;
         Files.Model.Jobs.Set_Background_Transfers (Model, True);
         for Attempt in Files_Suite.Support.Timing.Polling loop
            Step := Files.Job_Drivers.Foreground.Advance (Model, Settings, 1);
            exit when Files.Model.Testing.Paste_Execution_Done (Model) >= 2;
         end loop;
         Files_Suite.Support.Assert_Equal
           (Files.Model.Testing.Paste_Execution_Done (Model), 2, "two helper actions complete before cancelling");
         Assert (Files.Model.Jobs.Foreground_Job_Is_Active (Model), "the paste is still running when cancelled");
      end Run_Two;

      --  The paste cancelled after two actions: it ends, keeps them, writes
      --  neither of the others, and records an Undo of the two alone.
      procedure Check_Cancelled (What : String) is
      begin
         Step := Files_Suite.Support.Models.Finish_Paste (Model, Settings);
         Files_Suite.Support.Assert_Equal
           (Step.Status, Files.Operation_Results.Operation_Success, What & ": a cancelled paste ends without an error");
         Assert (Ada.Directories.Exists (Dest (1)) and then Ada.Directories.Exists (Dest (2)),
                 What & ": the completed copies are kept");
         Assert (not Ada.Directories.Exists (Dest (3)), What & ": the third item is not written");
         Assert (not Ada.Directories.Exists (Dest (4)), What & ": the fourth item is not written");
         for N in 1 .. Count loop
            Assert (Ada.Directories.Exists (Src (N)), What & ": every source remains");
         end loop;
         Files_Suite.Support.Assert_Equal
           (Natural (Files.Model.History.Undo_From_Paths (Model).Length), 2,
            What & ": the undo covers only the two completed writes");
      end Check_Cancelled;
   begin
      --  Cancelled between actions: no helper runs, and none is started.
      Run_Two (Large_Third => False);
      Files.Job_Drivers.Foreground.Cancel (Model);
      Check_Cancelled ("between actions");
      Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings));
      Files_Suite.Support.Assert_Equal
        (Step.Status, Files.Operation_Results.Operation_Success, "undo of the cancelled background paste succeeds");
      Assert (not Ada.Directories.Exists (Dest (1)) and then not Ada.Directories.Exists (Dest (2)),
              "undo removes the completed copies");

      --  Cancelled mid-copy: the third action's helper is held after its
      --  first block (FILES_TEST_COPY_PAUSE) until the cancel reaches it.
      Run_Two (Large_Third => True);
      declare
         Reached : constant String := Join (Root, "bg-copy-held");
         Held    : Boolean := False;
      begin
         Files_Suite.Support.Guards.Save (Environment, "FILES_TEST_COPY_PAUSE");
         Ada.Environment_Variables.Set ("FILES_TEST_COPY_PAUSE", Reached);
         Step := Files.Job_Drivers.Foreground.Advance (Model, Settings, 1);
         Ada.Environment_Variables.Clear ("FILES_TEST_COPY_PAUSE");
         for Attempt in Files_Suite.Support.Timing.Polling loop
            Held := Ada.Directories.Exists (Reached);
            exit when Held;
         end loop;
         Assert (Held, "the third action's helper is held part-way through its copy");
      end;
      Files.Job_Drivers.Foreground.Cancel (Model);
      Check_Cancelled ("mid-copy");
      Assert (Ada.Directories.Size (Src (3)) = 8_388_608, "the cut-short copy's source is complete");
   end Test_Background_Paste_Cancel;
