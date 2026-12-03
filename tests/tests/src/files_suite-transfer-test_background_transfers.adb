with Files.Model.Jobs;
with Files.Operations.Paste.Testing;
with Files.Operations.Paste;
with Files.File_System_Types;
with Files_Suite.Listings;
with Files.Operation_Results;
with Files_Suite.Support.Guards;
with Files_Suite.Support.Timing;
with Files_Suite.Support.Models;
separate (Files_Suite.Transfer)
   procedure Test_Background_Transfers (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Source   : constant String := Join (Root, "worker-source");
      Dest_Dir : constant String := Join (Root, "worker-dest");
      Dest     : constant String := Join (Dest_Dir, "worker-source");
      Action   : Files.Paste.Resolved_Action;
      Actions  : Files.Paste.Resolved_Action_Vectors.Vector;
      Job      : Files.Transfer_Jobs.Session;
      Finished : Boolean := False;
      Outcome  : Files.Transfer_Jobs.Job_Result;
      Model    : aliased Files.Model.Window_Model;
      Paste    : Files_Suite.Support.Guards.Paste_Guard (Model'Access);
      pragma Unreferenced (Paste);
      Load     : Files.File_System.Directory_Load_Result;
      Step     : Files.Operation_Results.Operation_Result;
      --  Restores the copy pause the last leg arms for its worker.
      Environment : Files_Suite.Support.Guards.Environment_Guard;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Dest_Dir);
      Write_Binary_File (Source, [1 .. 262_144 => 'w']);
      Action := (To_Unbounded_String (Source), To_Unbounded_String (Dest), False, False);
      Files.Transfer_Jobs.Start (Job, Action, Files.File_System_Types.Drop_Copy);
      declare
         Other_Owner : constant Files.Transfer_Jobs.Session := Job;
      begin
         Files.Transfer_Jobs.Reset (Job);
         for Attempt in Files_Suite.Support.Timing.Polling loop
            Files.Transfer_Jobs.Poll (Other_Owner, Finished, Outcome);
            exit when Finished;
         end loop;
         Assert (Finished and then Outcome.Mutation.Success, "a copied session keeps its worker alive");
      end;
      Files_Suite.Support.Assert_Equal
        (Project_Tools.Files.Read_Raw_File (Dest),
         Project_Tools.Files.Read_Raw_File (Source),
         "the worker copies every byte");

      Ada.Directories.Delete_File (Dest);
      Load := Files_Suite.Listings.Load_Directory (Dest_Dir, Settings);
      Files.Model.Initialize (Model, Dest_Dir, Load.Items, Root);
      Files.Model.Jobs.Set_Background_Transfers (Model, True);
      Actions.Append (Action);
      Files.Operations.Paste.Testing.Begin_Paste_Execution (Model, Actions, Files.File_System_Types.Drop_Copy);
      Step := Files_Suite.Support.Models.Finish_Paste (Model, Settings);
      Assert (not Files.Model.Jobs.Foreground_Job_Is_Active (Model), "the UI collects a completed background action");
      Files_Suite.Support.Assert_Equal
        (Step.Status,
         Files.Operation_Results.Operation_Success,
         "background completion reports success");
      Assert (Files.Model.History.Undo_Available (Model), "background writes record undo on the UI thread");
      Files_Suite.Support.Discard (Complete_Operation
                       (Model, Settings, Operation_Commands.Undo_Last (Model, Settings)));
      Assert (not Ada.Directories.Exists (Dest), "undo removes a background copy");

      Files.Operations.Paste.Testing.Begin_Paste_Execution (Model, Actions, Files.File_System_Types.Drop_Copy);
      Files.Job_Drivers.Foreground.Cancel (Model);
      Step := Files.Job_Drivers.Foreground.Advance (Model, Settings, 1);
      Assert (not Files.Model.Jobs.Foreground_Job_Is_Active (Model),
              "cancellation before launch finalizes immediately");
      Assert (not Ada.Directories.Exists (Dest), "a cancelled background action writes nothing");

      --  A worker cancelled part-way through its copy stops there: it
      --  publishes no partial file and removes what it wrote. The worker is
      --  held after its first block (FILES_TEST_COPY_PAUSE) until the
      --  cancel reaches it, so the copy is cut short on every run.
      declare
         File    : Ada.Streams.Stream_IO.File_Type;
         Buffer  : constant Ada.Streams.Stream_Element_Array (1 .. 65_536) := [others => 42];
         Reached : constant String := Join (Root, "copy-held");
         Held    : Boolean := False;
      begin
         Ada.Streams.Stream_IO.Create (File, Ada.Streams.Stream_IO.Out_File, Source);
         for Chunk in 1 .. 128 loop
            Ada.Streams.Stream_IO.Write (File, Buffer);
         end loop;
         Ada.Streams.Stream_IO.Close (File);
         Files_Suite.Support.Guards.Save (Environment, "FILES_TEST_COPY_PAUSE");
         Ada.Environment_Variables.Set ("FILES_TEST_COPY_PAUSE", Reached);
         Files.Transfer_Jobs.Start (Job, Action, Files.File_System_Types.Drop_Copy);
         Ada.Environment_Variables.Clear ("FILES_TEST_COPY_PAUSE");
         for Attempt in Files_Suite.Support.Timing.Polling loop
            Held := Ada.Directories.Exists (Reached);
            exit when Held;
         end loop;
         Assert (Held, "the worker is held part-way through its copy, after its first block is written");
      end;
      Files.Transfer_Jobs.Cancel (Job);
      for Attempt in Files_Suite.Support.Timing.Polling loop
         Files.Transfer_Jobs.Poll (Job, Finished, Outcome);
         exit when Finished;
      end loop;
      Assert (Finished, "a worker cancelled part-way responds to cancellation");
      Assert (not Outcome.Mutation.Success and then Outcome.Cancelled, "the cut-short worker reports cancellation");
      Assert (Ada.Directories.Size (Source) = 8_388_608, "worker cancellation retains the complete source");
      Assert (not Ada.Directories.Exists (Dest), "a cancelled worker removes its incomplete output");
      Files.Transfer_Jobs.Reset (Job);
   end Test_Background_Transfers;
