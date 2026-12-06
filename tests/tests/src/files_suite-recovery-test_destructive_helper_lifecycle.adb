with Files.Operations.Undo_Recording.Testing;
with Files.Operations.Testing;
with Files.Refresh.Watch;
with Files.Application.Windows.Testing;
with Files.Operations.History.Testing;
with Files.Operations.History;
with Files_Suite.Listings;
with Files.Model.Jobs;
with Files.Operation_Results;
with Files_Suite.Support.Guards;
with Files_Suite.Support.Timing;
with Files_Suite.Support.Models;
separate (Files_Suite.Recovery)
   procedure Test_Destructive_Helper_Lifecycle (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model : Files.Model.Window_Model;
      Watch : Files.Refresh.Watch.Watch_Session;
      Load : Files.File_System.Directory_Load_Result;
      Step : Files.Operation_Results.Operation_Result;
      Before : Instant;
      Started : Unbounded_String;
      Paths, Sources : Files.Types.String_Vectors.Vector;
      Action : Files.Undo.History.Undo_Entry;
      --  Restores what the test changes, on failure too.
      Environment : Files_Suite.Support.Guards.Environment_Guard;
      --  The stalled helper never finishes, so a command that waited for it
      --  would hang; the limit bounds only the launch, a process spawn that
      --  takes about half a second on the slow Windows and macOS Intel runners.
      type Kind is (Trash_Job, Delete_Job, Restore_Job, Empty_Job, Undo_Job, Redo_Job);
      procedure Release_Jobs is
      begin
         Files.Application.Windows.Testing.Release_Window_Jobs (Model, Watch);
      end Release_Jobs;
   begin
      Files_Suite.Support.Guards.Save (Environment, "FILES_TEST_STALL_OPERATIONS");
      Files_Suite.Support.Guards.Save (Environment, "XDG_DATA_HOME");
      for Job_Kind in Kind loop
         Reset_Root;
         Write_Binary_File (Join (Root, "victim.txt"), "victim bytes");
         Load := Files_Suite.Listings.Load_Directory (Root, Settings);
         Files.Model.Initialize (Model, Root, Load.Items, Root);
         Files.Operations.History.Testing.Clear_Undo (Model);
         Files.Model.Jobs.Set_Background_Transfers (Model, True);
         Select_Name (Model, "victim.txt");
         Paths.Clear;
         Sources.Clear;
         Paths.Append (To_Unbounded_String (Join (Root, "victim.txt")));
         if Job_Kind = Undo_Job then
            Files.Operations.Undo_Recording.Testing.Record_Undo
              (Model, Files.Undo.History.Undo_Delete_Created,
               Files_Suite.Support.Models.Undo_Items (Paths, To => Sources), Redoable => False);
         elsif Job_Kind = Redo_Job then
            Sources := Paths;
            Paths.Clear;
            Paths.Append (To_Unbounded_String (Join (Root, "new-copy.txt")));
            Action :=
              (Kind => Files.Undo.History.Undo_Delete_Created, Create_Kind => Files.Undo.History.Create_Copy,
               others => <>);
            for Index in Paths.First_Index .. Paths.Last_Index loop
               Action.Items.Append
                 (Files.Undo.History.Undo_Item'(From => Paths (Index), Forward => Sources (Index), others => <>));
            end loop;
            Files.Model.History.Push_Redo (Model, Action);
            Files.Operations.Undo_Recording.Settle_History (Model);
         end if;
         Ada.Environment_Variables.Set ("FILES_TEST_STALL_OPERATIONS", "1");
         Before := Now;
         Step :=
           (case Job_Kind is
               when Trash_Job => Operation_Commands.Delete_Selected (Model, Settings),
               when Delete_Job => Operation_Commands.Delete_Selected_Permanently (Model, Settings),
               when Restore_Job => Operation_Commands.Restore_Selected_From_Trash (Model, Settings),
               when Empty_Job => Operation_Commands.Empty_Trash (Model, Settings),
               when Undo_Job => Operation_Commands.Undo_Last (Model, Settings),
               when Redo_Job => Operation_Commands.Redo_Last (Model, Settings));
         --  Three checks, each naming itself: a failure on a slow runner
         --  has to say which one it was and how long the launch took.
         declare
            Taken : constant Span := Elapsed (Before);
         begin
            Files_Suite.Support.Assert_Equal
              (Step.Status,
               Files.Operation_Results.Operation_Success,
               Kind'Image (Job_Kind) & " command did not launch: "
               & Files.Operation_Results.Operation_Status'Image (Step.Status)
               & " " & To_String (Step.Error_Key));
            Assert_Within (Taken, Prompt_Limit, Kind'Image (Job_Kind) & " command returns before its helper finishes");
            Assert (Files.Model.Jobs.Foreground_Job_Is_Active (Model),
                    Kind'Image (Job_Kind) & " command left no background job running");
         end;
         declare
            Job : constant Files.Jobs.Process.Session := Files.Model.Jobs.Background_Operation (Model);
         begin
            Started := To_Unbounded_String (Files.Jobs.Process.Path (Job, "started"));
         end;
         for Attempt in Files_Suite.Support.Timing.Polling loop
            exit when Ada.Directories.Exists (To_String (Started));
         end loop;
         Assert (Ada.Directories.Exists (To_String (Started)), "the destructive helper reaches stalled work");
         if Job_Kind = Undo_Job then
            Files.Job_Drivers.Foreground.Cancel (Model);
            Step := Complete_Operation (Model, Settings, Step);
            Await_Scheduled_Read (Model, Settings, "destructive helper lifecycle");
         else
            Before := Now;
            Files.Application.Windows.Testing.Release_Window_Jobs (Model, Watch);
            Assert_Within (Before, Prompt_Limit, "window closure never joins a stalled destructive helper");
         end if;
         declare
            Context : constant String :=
              "cancellation before execution preserves source bytes and both history stacks ("
              & Kind'Image (Job_Kind) & ")";
         begin
            Assert (File_Has_Bytes (Join (Root, "victim.txt"), "victim bytes"), Context & ": source bytes");
            Assert (not Ada.Directories.Exists (Join (Root, "new-copy.txt")), Context & ": no new copy");
            Files_Suite.Support.Assert_Equal
              (Files.Model.History.Undo_Available (Model), Job_Kind = Undo_Job, Context & ": Undo stack");
            Files_Suite.Support.Assert_Equal
              (Files.Model.History.Redo_Available (Model), Job_Kind = Redo_Job, Context & ": Redo stack");
         end;
         Ada.Environment_Variables.Clear ("FILES_TEST_STALL_OPERATIONS");
      end loop;
      Reset_Root;
      Ada.Environment_Variables.Set ("XDG_DATA_HOME", Join (Root, "private-trash"));
      Write_Binary_File (Join (Root, "victim.txt"), "victim bytes");
      Load := Files_Suite.Listings.Load_Directory (Root, Settings);
      Files.Model.Initialize (Model, Root, Load.Items, Root);
      Files.Operations.History.Testing.Clear_Undo (Model);
      Files.Model.Jobs.Set_Background_Transfers (Model, True);
      Select_Name (Model, "victim.txt");
      Step := Complete_Operation (Model, Settings, Operation_Commands.Delete_Selected (Model, Settings));
      Await_Scheduled_Read (Model, Settings, "destructive helper lifecycle");
      Files_Suite.Support.Assert_Equal
        (Step.Status, Files.Operation_Results.Operation_Success, "background trash records complete Undo: status");
      Assert (Files.Model.History.Undo_Available (Model), "background trash records complete Undo: Undo recorded");
      Assert (not Ada.Directories.Exists (Join (Root, "victim.txt")),
              "background trash records complete Undo: source trashed");
      Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings));
      Await_Scheduled_Read (Model, Settings, "destructive helper lifecycle");
      Assert (Step.Status = Files.Operation_Results.Operation_Success
              and then File_Has_Bytes (Join (Root, "victim.txt"), "victim bytes"),
              "background Undo restores trash bytes");
      Select_Name (Model, "victim.txt");
      Ada.Directories.Delete_File (Join (Root, "victim.txt"));
      Step := Complete_Operation (Model, Settings, Operation_Commands.Delete_Selected (Model, Settings));
      Await_Scheduled_Read (Model, Settings, "destructive helper lifecycle");
      for Index in 1 .. Files.Model.Item_Count (Model) loop
         Assert (Files.Model.Visible_Item (Model, Index).Name /= To_Unbounded_String ("victim.txt"),
                 "a failed destructive operation relists the vanished source without invalidating its own refresh");
      end loop;
      Files_Suite.Support.Assert_Equal
        (Step.Status, Files.Operation_Results.Operation_Failed, "trashing a vanished source fails");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Last_Error_Key (Model), "error.trash.failed",
         "the failed operation's own error survives its successful background refresh");
      Write_Binary_File (Join (Root, "victim.txt"), "restorable bytes");
      Files_Suite.Support.Discard (Files.Operations.Refresh (Model, Settings));
      Await_Scheduled_Read (Model, Settings, "destructive helper lifecycle");
      Select_Name (Model, "victim.txt");
      Files_Suite.Support.Discard
        (Complete_Operation (Model, Settings, Operation_Commands.Delete_Selected (Model, Settings)));
      Await_Scheduled_Read (Model, Settings, "destructive helper lifecycle");
      Paths := Files.Model.History.Undo_From_Paths (Model);
      Load := Files_Suite.Listings.Load_Directory (Files.File_System.Trash.Trash_Files_Directory, Settings);
      Files.Model.Navigate_To (Model, Files.File_System.Trash.Trash_Files_Directory, Load.Items);
      Files.Operations.Testing.Settle_Current_Is_Trash (Model);
      Select_Name (Model, Ada.Directories.Simple_Name (To_String (Paths.First_Element)));
      Step := Complete_Operation
        (Model, Settings, Operation_Commands.Restore_Selected_From_Trash (Model, Settings));
      Await_Scheduled_Read (Model, Settings, "destructive helper lifecycle");
      Assert (Step.Status = Files.Operation_Results.Operation_Success
              and then File_Has_Bytes (Join (Root, "victim.txt"), "restorable bytes"),
              "the background restore command restores the complete original");
      Load := Files_Suite.Listings.Load_Directory (Root, Settings);
      Files.Model.Navigate_To (Model, Root, Load.Items);
      Select_Name (Model, "victim.txt");
      Step := Complete_Operation
        (Model, Settings, Operation_Commands.Delete_Selected_Permanently (Model, Settings));
      Await_Scheduled_Read (Model, Settings, "destructive helper lifecycle");
      Assert (Step.Status = Files.Operation_Results.Operation_Success
              and then not Ada.Directories.Exists (Join (Root, "victim.txt")),
              "background permanent deletion removes its selected source");
      Write_Binary_File (Join (Root, "victim.txt"), "empty trash bytes");
      Files_Suite.Support.Discard (Files.Operations.Refresh (Model, Settings));
      Await_Scheduled_Read (Model, Settings, "destructive helper lifecycle");
      Select_Name (Model, "victim.txt");
      Files_Suite.Support.Discard
        (Complete_Operation (Model, Settings, Operation_Commands.Delete_Selected (Model, Settings)));
      Await_Scheduled_Read (Model, Settings, "destructive helper lifecycle");
      Paths := Files.Model.History.Undo_From_Paths (Model);
      Step := Complete_Operation (Model, Settings, Operation_Commands.Empty_Trash (Model, Settings));
      Await_Scheduled_Read (Model, Settings, "destructive helper lifecycle");
      Assert (Step.Status = Files.Operation_Results.Operation_Success
              and then not Ada.Directories.Exists (To_String (Paths.First_Element)),
              "background empty trash purges only the private test trash backend");
      Files.Model.Jobs.Set_Background_Transfers (Model, False);
      Files.Operations.History.Testing.Clear_Undo (Model);
      Write_Binary_File (Join (Root, "checkpoint-target"), "preserve original bytes");
      Paths.Clear;
      Sources.Clear;
      Paths.Append (To_Unbounded_String (Join (Root, "checkpoint-target")));

      Files.Operations.Undo_Recording.Testing.Record_Undo
        (Model, Files.Undo.History.Undo_Delete_Created, Files_Suite.Support.Models.Undo_Items (Paths, To => Sources),
         Redoable => False);
      Write_Binary_File (Join (Root, "blocked-transport"), "a file cannot hold a checkpoint");
      Files.Jobs.Context.Initialize (Join (Root, "blocked-transport"));
      Step := Operation_Commands.Undo_Last (Model, Settings);
      Files.Jobs.Context.Initialize ("");
      Files_Suite.Support.Assert_Equal
        (Step.Status,
         Files.Operation_Results.Operation_Failed,
         "a checkpoint failure before mutation retains both the original and its retriable Undo action: status");
      Assert (Files.Model.History.Undo_Available (Model),
              "a checkpoint failure before mutation retains both the original and its retriable Undo action: "
              & "Undo retained");
      Assert (File_Has_Bytes (Join (Root, "checkpoint-target"), "preserve original bytes"),
              "a checkpoint failure before mutation retains both the original and its retriable Undo action: "
              & "original kept");
      Step := Operation_Commands.Undo_Last (Model, Settings);
      Assert (Step.Status = Files.Operation_Results.Operation_Success
              and then not Ada.Directories.Exists (Join (Root, "checkpoint-target")),
              "Undo retries successfully once checkpoint transport is available");
      Release_Jobs;
   exception
      when others => Files.Jobs.Context.Initialize (""); Release_Jobs; raise;
   end Test_Destructive_Helper_Lifecycle;
