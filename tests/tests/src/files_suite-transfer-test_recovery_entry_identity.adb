with Files.Jobs.Context.Testing;
with Files.Operations.History.Testing;
with Files.Operations.History;
with Files_Suite.Listings;
with Files.Model.Jobs;
with Files.Operation_Results;
with Files_Suite.Support.Guards;
with Files_Suite.Support.Timing;
with Files_Suite.Support.Disk;
separate (Files_Suite.Transfer)
   procedure Test_Recovery_Entry_Identity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model : aliased Files.Model.Window_Model;
      Paste : Files_Suite.Support.Guards.Paste_Guard (Model'Access);
      Step : Files.Operation_Results.Operation_Result;
      Source : constant String := Join (Root, "original");
      Dest : constant String := Join (Root, "original (copy)");
      Saved : constant String := Join (Root, "saved-original");
      Load : Files.File_System.Directory_Load_Result;
      Finished, Cancelled : Boolean;
      Mutation : Files.File_System.Mutation_Result;
      Entries : Files.Jobs.Context.Journal_Entry_Vectors.Vector;
      File : Ada.Streams.Stream_IO.File_Type;
      --  Restores what the test changes, on failure too.
      Environment : Files_Suite.Support.Guards.Environment_Guard;
   begin
      for Redo_Recovery in Boolean loop
         Reset_Root;
         Write_Binary_File (Source, "owned bytes");
         Load := Files_Suite.Listings.Load_Directory (Root, Settings);
         Files.Model.Initialize (Model, Root, Load.Items, Root);
         Files.Operations.History.Testing.Clear_Undo (Model);
         Files.Model.Jobs.Set_Background_Transfers (Model, True);
         Select_Name (Model, "original");
         if Redo_Recovery then
            --  Made and undone as a window does, each through its helper.
            Step := Complete_Operation (Model, Settings, Operation_Commands.Duplicate_Selected (Model, Settings));
            Files_Suite.Support.Assert_Equal
              (Step.Status,
               Files.Operation_Results.Operation_Success,
               "prepare redoable creation");
            Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings));
            Files_Suite.Support.Assert_Equal (Step.Status, Files.Operation_Results.Operation_Success,
                                              "prepare Redo recovery");
            Await_View (Model, Settings);
            Select_Name (Model, "original");
         end if;
         Files_Suite.Support.Guards.Save (Environment, "FILES_TEST_LOST_CREATION_METADATA");
         Ada.Environment_Variables.Set ("FILES_TEST_LOST_CREATION_METADATA", "1");
         Step := (if Redo_Recovery then Operation_Commands.Redo_Last (Model, Settings)
                  else Operation_Commands.Duplicate_Selected (Model, Settings));
         declare
            Job : constant Files.Jobs.Process.Session := Files.Model.Jobs.Background_Operation (Model);
         begin
            for Attempt in Files_Suite.Support.Timing.Polling loop
               Files.Jobs.Process.Poll (Job, Finished, Cancelled);
               exit when Finished;
            end loop;
            Assert (Finished and then Ada.Directories.Exists (Dest), "the helper published before metadata failure");
            if Ada.Directories.Exists (Files.Jobs.Process.Path (Job, "history")) then
               Ada.Directories.Delete_File (Files.Jobs.Process.Path (Job, "history"));
            end if;
            Ada.Directories.Create_Directory (Files.Jobs.Process.Path (Job, "history"));
            Assert (Hostkit.Fs.Move_No_Replace (Dest, Saved), "retain the published entry");
            Write_Binary_File (Dest, "unrelated replacement");
            --  The fault is over: put the variable back now, not at scope exit.
            Files_Suite.Support.Guards.Finalize (Environment);
            Step := Complete_Operation (Model, Settings, Step);
            Await_Scheduled_Read (Model, Settings, "recovery entry identity");
            Files_Suite.Support.Assert_Equal
              (Step.Status,
               Files.Operation_Results.Operation_Failed,
               "lost final metadata reports failure");
            if Redo_Recovery then
               Assert (Files.Model.History.Redo_Available (Model), "the interrupted Redo is retryable");
               Step := Complete_Operation (Model, Settings, Operation_Commands.Redo_Last (Model, Settings));
               Await_Scheduled_Read (Model, Settings, "recovery entry identity");
               Files_Suite.Support.Assert_Equal
                 (Step.Status,
                  Files.Operation_Results.Operation_Failed,
                  "retry rejects a replacement behind the recovered completion marker: status");
               Assert
                 (File_Is (Dest, "unrelated replacement"),
                  "retry rejects a replacement behind the recovered completion marker: replacement kept");
               Assert
                 (Files.Model.History.Redo_Available (Model),
                  "retry rejects a replacement behind the recovered completion marker: redo available");
               Mutation := Files.File_System.Delete_Permanently (Dest);
               Assert (Mutation.Success and then Hostkit.Fs.Move_No_Replace (Saved, Dest),
                       "restore the helper's completed publication for retry");
               Step := Complete_Operation (Model, Settings, Operation_Commands.Redo_Last (Model, Settings));
               Await_Scheduled_Read (Model, Settings, "recovery entry identity");
               Files_Suite.Support.Assert_Equal
                 (Step.Status,
                  Files.Operation_Results.Operation_Success,
                  "retry accepts the restored verified publication");
               Assert (Hostkit.Fs.Move_No_Replace (Dest, Saved),
                       "retain the verified publication for the Undo replacement check");
               Write_Binary_File (Dest, "unrelated replacement");
            end if;
            declare
               Recorded : constant String :=
                 (if Files.Model.History.Undo_Available (Model)
                    and then not Files.Model.History.Undo_Entries (Model).Last_Element.Items.Is_Empty
                  then To_String
                    (Files.Model.History.Undo_Entries (Model).Last_Element.Items.First_Element.Identity)
                  else "<none>");
            begin
               Assert (Files.Model.History.Undo_Available (Model)
                       and then Recorded = Files.File_Identities.Token (Saved),
                       "recovery uses the journaled original identity: redo="
                       & Boolean'Image (Redo_Recovery) & " recorded=[" & Recorded
                       & "] saved=[" & Files.File_Identities.Token (Saved) & "]");
            end;
         end;
         Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings));
         Await_Scheduled_Read (Model, Settings, "recovery entry identity");
         Assert (Step.Status = Files.Operation_Results.Operation_Failed
                 and then File_Is (Dest, "unrelated replacement"),
                 "recovered Undo refuses to delete the replacement");
         Mutation := Files.File_System.Delete_Permanently (Dest);
         Assert (Mutation.Success and then Hostkit.Fs.Move_No_Replace (Saved, Dest), "restore the owned output");
         Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings));
         Await_Scheduled_Read (Model, Settings, "recovery entry identity");
         Files_Suite.Support.Assert_Equal
           (Step.Status,
            Files.Operation_Results.Operation_Success,
            "recovery remains undoable for its owned output");
      end loop;
      declare
         Journal_Directory : constant String := Join (Root, "linked-created-journal");
         Victim            : constant String := Join (Root, "linked-created-victim");
         Journal           : constant String := Join (Journal_Directory, "created");
      begin
         Ada.Directories.Create_Directory (Journal_Directory);
         Write_Binary_File (Victim, "protected recovery journal");
         if Hostkit.Fs.Create_Hard_Link (Victim, Journal) then
            Files.Jobs.Context.Initialize (Journal_Directory);
            Files.Jobs.Context.Testing.Record_Created (Source);
            Files.Jobs.Context.Initialize ("");
            Entries := Files.Jobs.Context.Read_Created (Journal_Directory);
            Files_Suite.Support.Assert_Equal
              (Project_Tools.Files.Read_Raw_File (Victim),
               "protected recovery journal",
               "created journal I/O refuses a multiply-linked file: victim unchanged");
            Assert (Entries.Is_Empty, "created journal I/O refuses a multiply-linked file");
         else
            Files_Suite.Support.Disk.Link_Not_Made ("Test_Recovery_Entry_Identity", Files_Suite.Support.Disk.Hard_Link);
         end if;
      end;
      Ada.Directories.Create_Directory (Join (Root, "journal"));
      Files.Jobs.Context.Initialize (Join (Root, "journal"));
      Files.Jobs.Context.Testing.Record_Created (Source);
      Files.Jobs.Context.Initialize ("");
      Ada.Streams.Stream_IO.Open
        (File, Ada.Streams.Stream_IO.Append_File, Join (Join (Root, "journal"), "created"));
      String'Output (Ada.Streams.Stream_IO.Stream (File), "truncated destination");
      Ada.Streams.Stream_IO.Close (File);
      Entries := Files.Jobs.Context.Read_Created (Join (Root, "journal"));
      Assert (Natural (Entries.Length) = 1 and then Length (Entries.First_Element.Identity) > 0,
              "a truncated journal ignores incomplete records without losing earlier snapshots");
      --  Leases are created hidden on Windows, and Windows refuses to create
      --  over a hidden file, so each rewrite removes the journal first.
      Ada.Directories.Delete_File (Join (Join (Root, "journal"), "created"));
      Ada.Streams.Stream_IO.Create
        (File, Ada.Streams.Stream_IO.Out_File, Join (Join (Root, "journal"), "created"));
      Ada.Streams.Stream_IO.Set_Index
        (File, Ada.Streams.Stream_IO.Count (64 * 1024 * 1024 + 1));
      Character'Write (Ada.Streams.Stream_IO.Stream (File), 'x');
      Ada.Streams.Stream_IO.Close (File);
      Entries := Files.Jobs.Context.Read_Created (Join (Root, "journal"));
      Assert
        (Entries.Is_Empty,
         "an oversized recovery journal is rejected before allocating records");
      Ada.Directories.Delete_File (Join (Join (Root, "journal"), "created"));
      Ada.Streams.Stream_IO.Create
        (File, Ada.Streams.Stream_IO.Out_File,
         Join (Join (Root, "journal"), "created"));
      String'Output (Ada.Streams.Stream_IO.Stream (File), "files-created-3");
      String'Output (Ada.Streams.Stream_IO.Stream (File), "relative-destination");
      String'Output (Ada.Streams.Stream_IO.Stream (File), "");
      String'Output (Ada.Streams.Stream_IO.Stream (File), "identity");
      String'Output (Ada.Streams.Stream_IO.Stream (File), "revision");
      Ada.Streams.Stream_IO.Close (File);
      Entries := Files.Jobs.Context.Read_Created (Join (Root, "journal"));
      Assert (Entries.Is_Empty, "created recovery records reject relative destination paths");
      Ada.Streams.Stream_IO.Create
        (File, Ada.Streams.Stream_IO.Out_File,
         Join (Join (Root, "journal"), "moved"));
      String'Output (Ada.Streams.Stream_IO.Stream (File), "files-moved-1");
      String'Output (Ada.Streams.Stream_IO.Stream (File), Source);
      String'Output (Ada.Streams.Stream_IO.Stream (File), "relative-source");
      String'Output (Ada.Streams.Stream_IO.Stream (File), "identity");
      Ada.Streams.Stream_IO.Close (File);
      Entries := Files.Jobs.Context.Read_Moved (Join (Root, "journal"));
      Assert (Entries.Is_Empty, "moved recovery records reject relative source paths");
      Entries := Files.Jobs.Context.Read_Created ("relative-recovery-journal");
      Assert (Entries.Is_Empty, "recovery journal readers reject relative transport directories");
      Ada.Directories.Delete_File (Join (Join (Root, "journal"), "created"));
      Ada.Streams.Stream_IO.Create
        (File, Ada.Streams.Stream_IO.Out_File, Join (Join (Root, "journal"), "created"));
      String'Output (Ada.Streams.Stream_IO.Stream (File), Source);
      String'Output (Ada.Streams.Stream_IO.Stream (File), "old source");
      Ada.Streams.Stream_IO.Close (File);
      Entries := Files.Jobs.Context.Read_Created (Join (Root, "journal"));
      Assert (Entries.Is_Empty, "identity-free legacy journals fail closed");
   exception
      when others =>
         Files.Jobs.Context.Initialize ("");
         Files_Suite.Support.Guards.Release (Paste);
         if Ada.Streams.Stream_IO.Is_Open (File) then
            Ada.Streams.Stream_IO.Close (File);
         end if;
         raise;
   end Test_Recovery_Entry_Identity;
