with Files.Operations.Archives;
with Files.Controller.Operation_Commands;
with Files.UI_Types;
with Files.Operation_Results;
with Files.Operations.Undo_Recording;
with Files.Job_Drivers.Foreground;
with Files.File_System.Trash;
with Files.File_System.Permissions;
with Files.Protocol_Names;
with Files.Items;
with Files.Model.Testing;
with Files.File_Identities;
with Files.File_Identities.Testing;
with Files.Jobs.Cleanup;
with Files.Jobs.Scavenger;
with Files.Jobs.Transports;
with Files.IO.Private_Directories;
with Files.Jobs.Process;
with Files.Jobs.Process.Testing;
with Files.Jobs.Context;
with Files.Job_Payloads;
with Files.Jobs.Records;
with Files.Refresh;
with Files.Refresh.Testing;
with Ada.Calendar;
with Ada.Characters.Latin_1;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.IO_Exceptions;
with Interfaces;
with Files.Recovery_CLI;
with Ada.Strings;
with Ada.Streams;
with Ada.Streams.Stream_IO;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with AUnit;
with AUnit.Assertions;
with AUnit.Test_Cases;
with Project_Tools.Files;
with GNAT.OS_Lib;
with Hostkit.Host;
with Hostkit.Lease_Files;
with Hostkit.Process;
with Hostkit.Signals;
with Hostkit.Spawn;
with Files.Application.Windows;
with Files.Jobs.Copy_Context;
with Files.IO.Exclusive_Streams;
with Files.IO.Lease_Streams;
with Files.File_System;
with Files.Undo.Journal;
with Files.Model;
with Files.Model.History;
with Files.Model.Pasting;
with Files.Job_Drivers.Operation.Testing;
with Files.Operations;
with Files.Paste;
with Hostkit.Fs;
with Hostkit.Metadata;
with Files.Settings;
with Guikit.Shared_Bytes;
with Files.Types;
with Files.Transfer_Jobs;
with Files.Transfer_Jobs.Testing;
with Files_Suite.Support;
with Files_Suite.Operations_Support;
with Files.Jobs.Scavenger.Testing;
with Files.Undo.History;
with Files_Suite.Support.Timing;
with Files_Suite.Support.Guards;
with Files_Suite.Support.Disk;
with Files_Suite.Support.Models;

package body Files_Suite.Recovery is

   --  The command entry points the tests drive, by a short name.
   package Operation_Commands renames Files.Controller.Operation_Commands;

   use Ada.Strings.Unbounded;
   use AUnit.Assertions;
   use type Ada.Directories.File_Kind;
   use type Ada.Directories.File_Size;
   use type Hostkit.Host.Kind;
   use type Files.IO.Private_Directories.Create_Result;
   use type Files.Jobs.Transports.Claim_Outcome;
   use type Files.Operation_Results.Operation_Status;
   use type Files.Operations.Archives.Archive_Format;
   use type Interfaces.Unsigned_8;
   use type Hostkit.Lease_Files.Open_Outcome;
   use type Files.Types.Item_Kind;
   use type Files.Types.String_Vectors.Vector;
   use type Files.UI_Types.Search_Scope;
   use Files_Suite.Support;
   use Files_Suite.Support.Models;
   use Files_Suite.Support.Disk;
   use Files_Suite.Support.Guards;
   use Files_Suite.Support.Timing;
   use Files_Suite.Operations_Support;

   type Recovery_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Recovery_Test_Case) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Recovery_Test_Case);

   procedure Test_Destructive_Helper_Lifecycle (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Stage_Markers_Outlast_Failed_Delete (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Released_Recovery_Goes_To_Trash (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Interrupted_Release_Resumes (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Refused_Payload_Lookup_Keeps_Stage (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Refused_Stage_Lookup_Keeps_Record (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Emptied_Stage_Swept (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Unmarked_Stage_Survives_Sweep (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Emptied_Undo_Stage_Swept (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Abandoned_Unfilled_Stage_Swept (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Unfinished_Registry_Slots_Reclaimed (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Partial_Delete_Kept_In_Stage (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Held_Release_Marker_Skipped (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Recovery_Command_Line (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Background_Operations (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Job_Results_Follow_What_They_Depend_On (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Stale_Background_Results (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Background_Result_Mismatch (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Recovery_Registry_Bounded (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Sweep_Leaves_Registry_Open (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Helper_Shutdown (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Transport_Protocol_Gaps (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Copy_Journal_Validation (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Stale_Links_Temporary_Passed_Over (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Job_Request_Path_Validation (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Job_Item_Record_Validation (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Job_Item_Large_Account_Ids (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Operation_Result_Record_Validation (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Job_Item_Full_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Path_Move_Record_Validation (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Transfer_Record_Validation (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Replacement_Checkpoint_Validation (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Recovered_Checkpoint_Keeps_Result (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_A_Reasonless_Helper_Failure_Is_A_Failure (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_A_Failed_Result_Publish_Leaves_No_Stage (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Truncated_Persisted_Records (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Autonomous_Cleanup_Worker (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Cleanup_Exit_Verification (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Cleanup_Retry_Bound (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Reserve_Exception_Safety (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Transport_Cleanup_Retry (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Released_Job_Leaves_Registry_Alone (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_An_Unsearchable_Entry_Is_Not_Absent (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Job_Cancellation_Latches (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_A_Torn_Cancel_Marker_Is_Written_Again (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_A_Torn_Journal_Record_Is_Cut_Back (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Identity_Token_Round_Trips (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Helper_Lease_Survives_Parent (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Exclusive_Stream_Hardlink (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Transport_Stream_Blocks (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Scavenger_Coordinator_Failures (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Transport_Lease_Claims (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Startup_Transport_Recovery (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Unmarked_Transport_Recovery (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Unsafe_Recovery_Report (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Private_Directory_Hardening (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Scavenger_Shutdown (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Window_Job_Shutdown (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_A_Closing_Window_Cancels_Its_Job (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Transport_Cleanup_Guards (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Stage_Owner_Marker_Guards (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Stage_Record_Cleanup (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Foreground_Forgets_Removed_Stage (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Private_Record_Writes (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Stale_Temporaries_Swept (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Helper_Mode_Flags (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding function Name (T : Recovery_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("files jobs and recovery");
   end Name;

   overriding procedure Register_Tests (T : in out Recovery_Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Recovery_Registry_Bounded'Access,
         "verified deletes leave no recovery-registry record and stale records are reclaimed");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Sweep_Leaves_Registry_Open'Access,
         "a registry sweep lets the lock go for its slow work, so a Register meanwhile does not wait");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Released_Recovery_Goes_To_Trash'Access,
         "a replaced original kept for Undo goes to the trash under its own name when history ends");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Interrupted_Release_Resumes'Access,
         "an interrupted release is put back or finished, on every host");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Refused_Payload_Lookup_Keeps_Stage'Access,
         "a refused lookup of a payload never lets its stage be removed or its record forgotten");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Refused_Stage_Lookup_Keeps_Record'Access,
         "a refused lookup of a staged copy keeps its stage record for a later pass");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Emptied_Stage_Swept'Access,
         "the registry sweep removes a recovery stage whose payload is already gone");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Unmarked_Stage_Survives_Sweep'Access,
         "the registry sweep leaves a stage with no payload and no restore or release marker");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Emptied_Undo_Stage_Swept'Access,
         "a verified removal marks its stage before the entry leaves, so the sweep finishes it");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Abandoned_Unfilled_Stage_Swept'Access,
         "the registry sweep removes an unfilled stage older than a Preserve could still be filling");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Unfinished_Registry_Slots_Reclaimed'Access,
         "a failed Register leaves no slot or stage, and slots or stages a stopped one left are reclaimed");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Partial_Delete_Kept_In_Stage'Access,
         "a verified removal that stops part way keeps what is left in its stage, not under its name");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Held_Release_Marker_Skipped'Access,
         "the registry sweep leaves a release whose marker lease is held, and resumes it once released");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Recovery_Command_Line'Access,
         "--recover restores a payload, and --discard-recovery deletes only a recovery payload");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Background_Operations'Access,
         "duplicate, archive, extract and recursive searches use cancellable helpers");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Job_Results_Follow_What_They_Depend_On'Access,
         "a job's result stands through settings it does not depend on, and a read declined meanwhile is owed");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Stale_Background_Results'Access,
         "a background result never overwrites a newer view, and stays undoable");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Background_Result_Mismatch'Access,
         "a helper result that disagrees with its request is rejected but keeps its Undo");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Helper_Shutdown'Access, "closing a session never waits for blocked helper work");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Transport_Protocol_Gaps'Access,
         "transport creation crashes and cancellation failures retain safe recovery");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Copy_Journal_Validation'Access,
         "copy journals reject trailing transport data");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Stale_Links_Temporary_Passed_Over'Access,
         "a stale links.tmp a stopped helper left does not stop the next copy journal save");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Job_Request_Path_Validation'Access,
         "refresh, operation and watch requests reject relative or NUL-containing paths");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Job_Item_Record_Validation'Access,
         "directory signatures and job items reject invalid paths and thumbnails");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Job_Item_Large_Account_Ids'Access,
         "job items carry user and group ids from 2**31 up, in the format Natural ids had");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Operation_Result_Record_Validation'Access,
         "operation results round-trip and reject oversized actions");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Job_Item_Full_Round_Trip'Access,
         "a job item round-trips every field, none swapped with a same-typed neighbour");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Path_Move_Record_Validation'Access,
         "path moves round-trip with their kind and reject a kind that does not match the new path");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Transfer_Record_Validation'Access,
         "transfer results and requests reject inconsistent or multiply-linked records");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Replacement_Checkpoint_Validation'Access,
         "replacement checkpoints reject trailing fields and linked files");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Recovered_Checkpoint_Keeps_Result'Access,
         "an unreadable replacement checkpoint keeps the backup the result reported");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_A_Reasonless_Helper_Failure_Is_A_Failure'Access,
         "a helper failure that carries no reason is still a failure, never an empty key");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_A_Failed_Result_Publish_Leaves_No_Stage'Access,
         "a job result that could not be published leaves no staged file to refuse the next");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Truncated_Persisted_Records'Access,
         "every strict prefix of persisted job and history records is rejected");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Autonomous_Cleanup_Worker'Access,
         "session disposal autonomously reaps a stalled cleanup worker");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Cleanup_Exit_Verification'Access,
         "cleanup helper success is verified before retry state is discarded");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Cleanup_Retry_Bound'Access,
         "permanent cleanup worker failures have a bounded parent retry count");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Reserve_Exception_Safety'Access,
         "failed job reservation leaves no active state and a later reservation succeeds");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Transport_Cleanup_Retry'Access, "failed ordinary transport cleanup retries while idle");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Released_Job_Leaves_Registry_Alone'Access,
         "releasing a job removes its transport off the caller's task, without the recovery registry");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_An_Unsearchable_Entry_Is_Not_Absent'Access,
         "an entry the host refuses to look up is never taken as absent");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Job_Cancellation_Latches'Access,
         "a helper sees its cancellation within a check interval, and once seen it stays seen");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_A_Torn_Cancel_Marker_Is_Written_Again'Access,
         "a cancel marker left torn is written again whole, so the job can still be cancelled");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_A_Torn_Journal_Record_Is_Cut_Back'Access,
         "a journal record a full disk cut short is taken back, so the records after it are read");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Identity_Token_Round_Trips'Access,
         "An identity token parses back to what made it");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Helper_Lease_Survives_Parent'Access,
         "a helper keeps recovery out after parent exit and fails closed if recovery wins");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Exclusive_Stream_Hardlink'Access,
         "exclusive transport streams refuse hardlinks without truncating their target");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Transport_Stream_Blocks'Access,
         "transport streams buffer in blocks and read back exactly what was written");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Scavenger_Coordinator_Failures'Access,
         "startup recovery completes when its coordinator cannot launch or fails");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Transport_Lease_Claims'Access,
         "transport lease claims distinguish live, missing and replaced leases");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Startup_Transport_Recovery'Access,
         "startup scavenging removes crashed transports while preserving live and development ones");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Unmarked_Transport_Recovery'Access,
         "unmarked pre-lease transports are preserved and never claimed by age alone");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Unsafe_Recovery_Report'Access,
         "unsafe recovery is reported through a validated marker, never a planted hardlink");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Private_Directory_Hardening'Access,
         "private directory creation reports collisions and rejects links");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Scavenger_Shutdown'Access, "scavenger shutdown reaps a stalled coordinator before returning");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Window_Job_Shutdown'Access, "closing one window stops its stalled jobs while another remains active");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_A_Closing_Window_Cancels_Its_Job'Access,
         "closing a window cancels its job with the grace a cancel gives, and keeps a paste's progress in its history");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Transport_Cleanup_Guards'Access,
         "transport cleanup refuses unmarked, leased, linked and replaced directories");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Stage_Owner_Marker_Guards'Access,
         "stage cleanup rejects forged owner markers and retries the restored stage");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Stage_Record_Cleanup'Access, "cleanup deletes only staging directories owned by its job");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Foreground_Forgets_Removed_Stage'Access,
         "a foreground stage removed from outside does not keep the foreground cleanup from running");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Private_Record_Writes'Access, "private records are owner-only, never over an entry, never left half");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Stale_Temporaries_Swept'Access,
         "stale temporaries of our own are swept, every other entry is kept");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Helper_Mode_Flags'Access, "every helper flag reads back as its mode, and only those do");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Stage_Markers_Outlast_Failed_Delete'Access,
         "a stage whose delete fails partway keeps its owner file and markers for the sweep");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Destructive_Helper_Lifecycle'Access,
         "destructive helpers preserve history and remain cancellable while stalled");
   end Register_Tests;

   procedure Test_Stage_Markers_Outlast_Failed_Delete (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Destructive_Helper_Lifecycle (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Private_Record_Writes (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Stale_Temporaries_Swept (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Helper_Mode_Flags (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Recovery_Command_Line (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Released_Recovery_Goes_To_Trash (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Interrupted_Release_Resumes (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Refused_Payload_Lookup_Keeps_Stage (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Refused_Stage_Lookup_Keeps_Record (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Emptied_Stage_Swept (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Unmarked_Stage_Survives_Sweep (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Emptied_Undo_Stage_Swept (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Abandoned_Unfilled_Stage_Swept (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Unfinished_Registry_Slots_Reclaimed (T : in out AUnit.Test_Cases.Test_Case'Class)
     is separate;
   procedure Test_Partial_Delete_Kept_In_Stage (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Held_Release_Marker_Skipped (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Recovery_Registry_Bounded (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Sweep_Leaves_Registry_Open (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Background_Operations (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Job_Results_Follow_What_They_Depend_On (T : in out AUnit.Test_Cases.Test_Case'Class)
     is separate;

   procedure Test_Stale_Background_Results (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Background_Result_Mismatch (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Window_Job_Shutdown (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_A_Closing_Window_Cancels_Its_Job (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Transport_Protocol_Gaps (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Copy_Journal_Validation (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Stale_Links_Temporary_Passed_Over (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Job_Request_Path_Validation (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Job_Item_Record_Validation (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Job_Item_Large_Account_Ids (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Operation_Result_Record_Validation (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Job_Item_Full_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Path_Move_Record_Validation (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Transfer_Record_Validation (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Replacement_Checkpoint_Validation (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Recovered_Checkpoint_Keeps_Result (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_A_Reasonless_Helper_Failure_Is_A_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_A_Failed_Result_Publish_Leaves_No_Stage (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Truncated_Persisted_Records (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Helper_Shutdown (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Autonomous_Cleanup_Worker (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Cleanup_Exit_Verification (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Cleanup_Retry_Bound (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Reserve_Exception_Safety (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Transport_Cleanup_Retry (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Released_Job_Leaves_Registry_Alone (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_An_Unsearchable_Entry_Is_Not_Absent (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Job_Cancellation_Latches (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_A_Torn_Cancel_Marker_Is_Written_Again (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_A_Torn_Journal_Record_Is_Cut_Back (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Identity_Token_Round_Trips (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Helper_Lease_Survives_Parent (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Exclusive_Stream_Hardlink (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Transport_Stream_Blocks (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Scavenger_Coordinator_Failures (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Transport_Lease_Claims (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Startup_Transport_Recovery (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Unmarked_Transport_Recovery (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Unsafe_Recovery_Report (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Private_Directory_Hardening (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Scavenger_Shutdown (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Transport_Cleanup_Guards (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Stage_Owner_Marker_Guards (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Stage_Record_Cleanup (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Foreground_Forgets_Removed_Stage (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Recovery_Test_Case));
      return Result;
   end Suite;

end Files_Suite.Recovery;
