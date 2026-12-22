with Hostkit.Lease_Files;
with Files_Suite.Listings;
with Files.Model.Jobs;
with Files.Model.Filtering;
with Files.Operations.Paste.Testing;
with Files.File_System_Types;
with Files.Operation_Results;
with Files_Suite.Support.Timing;
with Files_Suite.Support.Models;
separate (Files_Suite.Refresh)
   procedure Test_Owed_Reloads (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model    : Files.Model.Window_Model;
      Load     : Files.File_System.Directory_Load_Result;
      Step     : Files.Operation_Results.Operation_Result;
      Applied  : Boolean;

      procedure Await_Job (Job : Files.Jobs.Process.Session; What : String) is
         Finished, Cancelled : Boolean := False;
      begin
         for Attempt in Files_Suite.Support.Timing.Polling loop
            Files.Jobs.Process.Poll (Job, Finished, Cancelled);
            exit when Finished;
         end loop;
         Assert (Finished and then not Cancelled, What);
      end Await_Job;
   begin
      --  Its files are .dat, not text a listing owes a thumbnail page for:
      --  the debts here are the reads, never a thumbnail's.
      Reset_Root;
      Write_Binary_File (Join (Root, "a.dat"), "a");
      Files_Suite.Support.Models.Open_Folder (Model, Root, Settings);

      --  An operation that finishes after an edit in the same view (here a new
      --  diagnostic) cannot apply its old snapshot, but must still relist.
      Select_Name (Model, "a.dat");
      Step := Operation_Commands.Duplicate_Selected (Model, Settings);
      Await_Job (Files.Model.Jobs.Background_Operation (Model), "the duplicate helper finishes");
      Files.Model.Set_Error (Model, "error.undo.failed");
      Step := Files_Suite.Support.Models.Finish_Paste (Model, Settings);
      Files_Suite.Support.Assert_Equal (Step.Status, Files.Operation_Results.Operation_Success,
                                        "the duplicate completes");
      Await_Scheduled_Read (Model, Settings, "owed reloads");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Item_Count (Model),
         2,
         "an operation outliving an edit in its own view still relists that view");

      --  A forced refresh outdated by an edit is discarded but owed, and the
      --  owed reload keeps the newer diagnostic.
      Write_Binary_File (Join (Root, "late.dat"), "late");
      Step := Files.Operations.Refresh (Model, Settings);
      Await_Job (Files.Model.Jobs.Background_Refresh (Model), "the refresh helper finishes");
      Files.Model.Set_Error (Model, "error.trash.restore_exists");
      Applied := Files.Refresh.Advance (Model, Settings);
      Assert (not Applied and then Files.Model.Item_Count (Model) = 2,
              "a read outdated by an edit is not applied");
      Assert (Files.Model.Refresh_Is_Owed (Model) and then Files.Model.Owed_Refresh_Force (Model),
              "the discarded forced read leaves a forced reload owed");
      Files.Refresh.Resume_Owed (Model, Settings);
      Assert (Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Model))
              and then not Files.Model.Refresh_Is_Owed (Model),
              "resuming relaunches the owed reload and settles the debt");
      Await_Scheduled_Read (Model, Settings, "owed reloads");
      Assert (Files.Model.Item_Count (Model) = 3
              and then Files.Model.Last_Error_Key (Model) = "error.trash.restore_exists",
              "the owed reload lists the new file and keeps the newer diagnostic");

      --  A modal job starting while a read runs cancels the read, and owes it:
      --  the job's own result need not cover it.
      Step := Files.Operations.Refresh (Model, Settings);
      Await_Job (Files.Model.Jobs.Background_Refresh (Model), "the refresh helper finishes before the job");
      declare
         Idle : Files.Jobs.Process.Session;
      begin
         Files.Model.Jobs.Begin_Operation_Job (Model, Idle, "operation.duplicate");
      end;
      Applied := Files.Refresh.Advance (Model, Settings);
      Assert (not Applied and then Files.Model.Refresh_Is_Owed (Model),
              "a read cancelled by a modal job is owed");
      Files.Model.Jobs.End_Foreground_Job (Model);
      Files.Refresh.Resume_Owed (Model, Settings);
      Await_Scheduled_Read (Model, Settings, "owed reloads");
      Assert (not Files.Model.Refresh_Is_Owed (Model), "the owed read runs once the job is done");

      --  An operation helper starting while a forced read runs (thumbnails
      --  to make, a hidden filter to apply) owes that read, forced: the
      --  helper's own result need not reload -- here a search whose query
      --  was typed over before it ended, discarded unshown -- so the forced
      --  read is started again only by Resume_Owed once the helper is done.
      Step := Files.Operations.Refresh (Model, Settings);
      Assert (Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Model)),
              "a forced read is in flight");
      Files.Model.Filtering.Set_Filter (Model, "a");
      Step := Operation_Commands.Run_Search (Model, Settings, Files.UI_Types.Search_Names);
      Assert (Files.Model.Jobs.Foreground_Job_Is_Active (Model)
              and then not Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Model))
              and then Files.Model.Refresh_Is_Owed (Model) and then Files.Model.Owed_Refresh_Force (Model),
              "an operation helper starting releases the read in flight and owes it, forced");
      Files.Model.Filtering.Set_Filter (Model, "ab");
      Step := Files_Suite.Support.Models.Finish_Paste (Model, Settings);
      Assert (not Files.Model.Jobs.Foreground_Job_Is_Active (Model)
              and then not Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Model))
              and then not Files.Model.Filtering.Search_Results_Are_Active (Model),
              "the discarded search ends without reading the view again");
      Assert (Files.Model.Refresh_Is_Owed (Model) and then Files.Model.Owed_Refresh_Force (Model),
              "the forced read is still owed once the helper is done");
      Files.Refresh.Resume_Owed (Model, Settings);
      Assert (Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Model))
              and then not Files.Model.Refresh_Is_Owed (Model),
              "Resume_Owed starts the owed forced read and settles the debt");
      Await_Scheduled_Read (Model, Settings, "owed reloads");
      Files.Model.Filtering.Set_Filter (Model, "");

      --  A paste starting while a forced read runs owes it with its own
      --  Force too (Begin_Paste_Execution). Every paste ends in a forced
      --  reload of its own (Finalize_Paste_Execution), and only a forced
      --  read pays a forced debt: so it is that reload which pays it -- the
      --  debt kept until the paste's own read starts, nothing left for
      --  Resume_Owed after. (Resume_Owed paying a debt a helper left is the
      --  discarded search's leg above, and the unforced read's below.)
      Write_Binary_File (Join (Root, "pasted-source.dat"), "pasted");
      Ada.Directories.Create_Path (Join (Root, "paste-into"));
      Step := Files.Operations.Refresh (Model, Settings);
      Assert (Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Model)),
              "a forced read is in flight before the paste");
      declare
         Actions : Files.Paste.Resolved_Action_Vectors.Vector;
      begin
         Actions.Append
           (Files.Paste.Resolved_Action'
              (Source_Path => To_Unbounded_String (Join (Root, "pasted-source.dat")),
               Dest_Path   => To_Unbounded_String (Join (Join (Root, "paste-into"), "pasted-source.dat")),
               Skip        => False,
               Replaced    => False));
         Files.Operations.Paste.Testing.Begin_Paste_Execution (Model, Actions, Files.File_System_Types.Drop_Copy);
      end;
      Assert (not Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Model))
              and then Files.Model.Refresh_Is_Owed (Model) and then Files.Model.Owed_Refresh_Force (Model),
              "a paste starting releases the forced read in flight and owes it, forced");
      Step := Files_Suite.Support.Models.Finish_Paste (Model, Settings);
      Assert (Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Model))
              and then not Files.Model.Refresh_Is_Owed (Model),
              "the paste's own forced reload starts and pays the forced read owed over the paste");
      Await_Scheduled_Read (Model, Settings, "the paste's reload");
      Files.Refresh.Resume_Owed (Model, Settings);
      Assert (not Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Model))
              and then not Files.Model.Refresh_Is_Owed (Model),
              "nothing is left owed for Resume_Owed once the paste's read landed");

      --  An unforced read does not pay a forced debt: Resume_Owed still
      --  starts the forced read once it ends.
      Files.Model.Note_Owed_Refresh (Model, Force => True, Select_Name => "");
      Step := Files.Refresh.Start (Model, Settings);
      Assert (Files.Model.Refresh_Is_Owed (Model) and then Files.Model.Owed_Refresh_Force (Model),
              "an unforced read leaves a forced reload owed");
      Await_Scheduled_Read (Model, Settings, "owed reloads");
      Files.Refresh.Resume_Owed (Model, Settings);
      Assert (Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Model))
              and then not Files.Model.Refresh_Is_Owed (Model),
              "the forced reload is started once the unforced one ends, and settles the debt");
      Await_Scheduled_Read (Model, Settings, "owed reloads");

      --  Navigation loads the new view itself, so it cancels the debt.
      --  (The folder pasted into goes first: a listing with a subfolder
      --  owes the background look inside it, which is not this debt.)
      Ada.Directories.Delete_Tree (Join (Root, "paste-into"));
      Write_Binary_File (Join (Root, "later.dat"), "later");
      Step := Files.Operations.Refresh (Model, Settings);
      Await_Job (Files.Model.Jobs.Background_Refresh (Model), "the second refresh helper finishes");
      Files.Model.Set_Error (Model, "error.undo.failed");
      Files_Suite.Support.Discard (Files.Refresh.Advance (Model, Settings));
      Assert (Files.Model.Refresh_Is_Owed (Model), "the outdated read is owed again");
      Load := Files_Suite.Listings.Load_Directory (Root, Settings);
      Files.Model.Navigate_To (Model, Root, Load.Items);
      Assert (not Files.Model.Refresh_Is_Owed (Model),
              "navigating, even to the same path, makes an owed reload moot");

      --  A forced read selecting one item (a.dat, as a rename's reload
      --  selects the renamed item) is in flight when another item is
      --  duplicated: the stopped read is owed without its selection, and
      --  the helper's snapshot -- the view now -- settles it, so the copy
      --  stays selected and no later read takes the selection back.
      Step := Files.Refresh.Start (Model, Settings, Force => True, Select_Path => Join (Root, "a.dat"));
      Assert (Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Model)),
              "a forced read selecting a.dat is in flight");
      Select_Name (Model, "later.dat");
      Step := Operation_Commands.Duplicate_Selected (Model, Settings);
      Assert (Files.Model.Refresh_Is_Owed (Model)
              and then Files.Model.Owed_Refresh_Force (Model)
              and then Files.Model.Owed_Refresh_Path (Model) = ""
              and then Files.Model.Owed_Refresh_Selection (Model) = "",
              "the stopped read is owed, forced, without the item it was to select");
      Step := Files_Suite.Support.Models.Finish_Paste (Model, Settings);
      Files_Suite.Support.Assert_Equal (Step.Status, Files.Operation_Results.Operation_Success,
                                        "the duplicate completes");
      Assert (not Files.Model.Refresh_Is_Owed (Model),
              "the helper's snapshot of the view settles the read stopped when it began");
      declare
         Copy : constant String := Files.Model.Selection.Selected_Name (Model);
      begin
         Assert (Copy /= "a.dat" and then Copy /= "later.dat"
                 and then Copy'Length > 5 and then Copy (Copy'First .. Copy'First + 4) = "later",
                 "the copy is selected, got " & Copy);
         Files.Refresh.Resume_Owed (Model, Settings);
         Assert (not Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Model)),
                 "no owed read runs afterwards");
         Files_Suite.Support.Assert_Equal (Files.Model.Selection.Selected_Name (Model), Copy,
                                           "the copy stays selected");
      end;

      --  A read of a folder the window has since left (it moved on before
      --  the poll that would drop the read) is owed to nothing when a job
      --  starts in the new folder.
      Ada.Directories.Create_Path (Join (Root, "elsewhere"));
      Write_Binary_File (Join (Join (Root, "elsewhere"), "e.dat"), "e");
      Step := Files.Refresh.Start (Model, Settings, Force => True);
      Assert (Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Model)),
              "a forced read of the first folder is in flight");
      Load := Files_Suite.Listings.Load_Directory (Join (Root, "elsewhere"), Settings);
      Files.Model.Navigate_To (Model, Join (Root, "elsewhere"), Load.Items);
      Select_Name (Model, "e.dat");
      Step := Operation_Commands.Duplicate_Selected (Model, Settings);
      Assert (not Files.Model.Refresh_Is_Owed (Model)
              and then not Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Model)),
              "the first folder's read is let go, owed to nothing in the new one");
      Step := Files_Suite.Support.Models.Finish_Paste (Model, Settings);
      Await_View (Model, Settings);

      --  A request that cannot be read -- cut to nothing, or cut after its
      --  leading fields -- stops the read but loses nothing: whether the
      --  poll finds it so or a job stopping the read does, it is owed
      --  forced, selecting nothing, and the owed read lands.
      declare
         --  Start an unforced read selecting e.dat, let its helper end, and
         --  cut its request to Keep bytes (Keep < 0: that many off the end).
         procedure Unreadable_Read (Keep : Long_Long_Integer) is
            Request_Path : constant String :=
              Files.Jobs.Process.Path (Files.Model.Jobs.Background_Refresh (Model), Files.Jobs.Process.Request_File);
            Lease   : Hostkit.Lease_Files.Lease;
            Opened  : Hostkit.Lease_Files.Open_Outcome;
            use type Hostkit.Lease_Files.Open_Outcome;
         begin
            Assert (Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Model))
                    and then not Files.Model.Refresh_Is_Owed (Model),
                    "an unforced read is in flight, nothing owed");
            Await_Job (Files.Model.Jobs.Background_Refresh (Model), "the read's helper ends");
            Opened := Hostkit.Lease_Files.Open (Request_Path, Hostkit.Lease_Files.Shared, Writable => True,
                                                Item => Lease);
            if Opened /= Hostkit.Lease_Files.Opened then
               Opened := Hostkit.Lease_Files.Open (Request_Path, Hostkit.Lease_Files.Exclusive, Writable => True,
                                                   Item => Lease);
            end if;
            Assert (Opened = Hostkit.Lease_Files.Opened, "the request opens to be cut: " & Opened'Image);
            declare
               Size : constant Long_Long_Integer := Hostkit.Lease_Files.Size (Lease);
               Cut  : constant Boolean :=
                 Hostkit.Lease_Files.Truncate (Lease, (if Keep >= 0 then Keep else Size + Keep));
            begin
               Hostkit.Lease_Files.Release (Lease);
               Assert (Cut and then Size > 16, "the request is cut");
            end;
         end Unreadable_Read;

         procedure Assert_Owed_Forced (What : String) is
         begin
            Assert (not Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Model)),
                    What & ": the read is let go");
            Assert (Files.Model.Refresh_Is_Owed (Model)
                    and then Files.Model.Owed_Refresh_Force (Model)
                    and then Files.Model.Owed_Refresh_Selection (Model) = ""
                    and then Files.Model.Owed_Refresh_Path (Model) = "",
                    What & ": owed forced, selecting nothing");
            Files.Refresh.Resume_Owed (Model, Settings);
            Assert (Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Model))
                    and then not Files.Model.Refresh_Is_Owed (Model),
                    What & ": the owed read is started");
            Await_Scheduled_Read (Model, Settings, "owed reloads");
         end Assert_Owed_Forced;
      begin
         Step := Files.Refresh.Start (Model, Settings, Force => False, Select_Name => "e.dat");
         Unreadable_Read (Keep => 0);
         Applied := Files.Refresh.Advance (Model, Settings);
         Assert (not Applied, "a read whose request is cut to nothing is not applied");
         Assert_Owed_Forced ("the poll finding the request cut to nothing");

         Step := Files.Refresh.Start (Model, Settings, Force => False, Select_Name => "e.dat");
         Unreadable_Read (Keep => -8);
         Applied := Files.Refresh.Advance (Model, Settings);
         Assert (not Applied, "a read whose request is cut short is not applied");
         Assert_Owed_Forced ("the poll finding the request cut after its leading fields");

         Step := Files.Refresh.Start (Model, Settings, Force => False, Select_Name => "e.dat");
         Unreadable_Read (Keep => 0);
         Files.Refresh.Owe_In_Flight (Model);
         Assert_Owed_Forced ("a job stopping a read whose request is cut");
      end;
   exception
      when others =>
         Files.Refresh.Cancel (Model);
         raise;
   end Test_Owed_Reloads;
