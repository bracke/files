with Ada.Finalization;
with Ada.Real_Time;
with Ada.Streams;
with Files.Jobs.Helper_Modes;
with Files.Protocol_Names;
with Files.Types;
with Files.Jobs.Transports;
private with Hostkit.Lease_Files;
with Hostkit.Spawn;

--  Reference-counted helper processes; releasing a window never waits for I/O.
package Files.Jobs.Process is
   type Session is new Ada.Finalization.Controlled with private;

   --  The files of a job's private directory (Files.Protocol_Names').
   Request_File : constant String := Files.Protocol_Names.Request_File;
   Result_File  : constant String := Files.Protocol_Names.Result_File;

   --  @param Job Session to reserve a private transport directory for.
   procedure Reserve (Job : in out Session);

   --  @param Job Reserved session.
   --  @param Name Transport file basename.
   --  @return Full path inside the private job directory, or empty for no job.
   function Path (Job : Session; Name : String) return String;

   --  Start a reserved job the one way every job starts: Write fills its
   --  request file, which is checked against the transport bound
   --  (Files.Jobs.Records.Max_Transport_Bytes) and closed, then the helper for
   --  Mode is started on it. On a failure the request file is closed and the
   --  exception propagates; the job stays reserved for the caller to reset.
   --  @param Job Reserved session to launch.
   --  @param Mode The helper to start.
   --  @param Write Writes the request's records, header first.
   --  @param Secret What the helper is given beside it, never on a disk
   --  (Files.Jobs.Helper_Modes.Start_Helper); "" for none.
   procedure Launch_With_Request
     (Job   : in out Session;
      Mode  : Files.Jobs.Helper_Modes.Helper_Mode;
      Write : not null access procedure (Stream : not null access Ada.Streams.Root_Stream_Type'Class);
      Secret : String := "");

   --  @param Job Session to inspect without waiting.
   --  @param Finished True when its helper has stopped.
   --  @param Cancelled True when cancellation was requested.
   procedure Poll (Job : Session; Finished : out Boolean; Cancelled : out Boolean);

   --  @param Job Session whose helper should stop cooperatively, then forcibly.
   procedure Cancel (Job : Session);

   --  Have the helper wait where it next asks whether it is cancelled, or go
   --  on. A cancel reaches a helper that waits.
   --  @param Job Session whose helper is to wait; nothing without one.
   --  @param Paused Whether it is to wait.
   --  @return Whether the helper was told; a refusal can be tried again.
   function Set_Paused (Job : Session; Paused : Boolean) return Boolean;

   --  @param Job Session to inspect.
   --  @return True when a transport directory is reserved.
   function Active (Job : Session) return Boolean;

   --  Run Action on this reserved session's transport directory and the
   --  lease the session holds on it (stage records are cleaned only while
   --  it is held: Files.Jobs.Context); nothing for a session not reserved.
   --  @param Job Session whose transport Action is given.
   --  @param Action What to do with the transport directory and its lease.
   --  @param Owner (Action's) The lease Job holds on Directory.
   procedure With_Transport
     (Job    : Session;
      Action : not null access procedure (Directory : String; Owner : Files.Jobs.Transports.Lease));

   --  Release a reference. The last one stops the helper without waiting and
   --  hands the transport to the orphan reaper, which removes it: releasing a
   --  session does no filesystem work on the caller's task.
   --  @param Job Session to release.
   procedure Reset (Job : in out Session);

   --  Request the orphan reaper's shutdown and wait at most about two seconds for its task
   --  to terminate. The caller must exit explicitly if Stopped is False,
   --  because Ada task finalization would otherwise wait without a bound.
   --  @param Stopped True only when the reaper task completed normally.
   procedure Shutdown (Stopped : out Boolean);

   --  @param Directory Transport directory passed to a helper.
   --  @return True when the parent requested cooperative cancellation.
   function Cancellation_Requested (Directory : String) return Boolean;

   --  @param Directory Transport directory passed to a helper.
   --  @return True while the parent wants the helper to wait.
   function Pause_Requested (Directory : String) return Boolean;

private

   --  After a cleanup worker fails, the next attempt waits this long so a
   --  transient refusal (a sharing violation, a busy volume) can clear
   --  instead of being retried at reaper-poll rate: Cleanup.Reaper_Retry_Wait,
   --  scaled by Cleanup.Retry_Delay_Scale as the worker's own backoff is.
   --
   --  @return The wait.
   function Cleanup_Retry_Delay return Ada.Real_Time.Time_Span;

   --  @param Job Reserved session to launch.
   --  @param Mode Internal helper command identifying its request format.
   --  @param Secret What the helper is given through a pipe; "" for none.
   procedure Launch (Job : in out Session; Mode : String; Secret : String := "");
   --  Test seam: the next Launch is refused as a failed spawn is.
   Test_Refuse_Next_Launch : Boolean := False;
   pragma Atomic (Test_Refuse_Next_Launch);
   --  Test seam: how many times the orphan reaper has tried to remove a
   --  released transport itself. Written by the reaper task alone.
   Test_Removal_Attempts : Natural := 0;
   pragma Atomic (Test_Removal_Attempts);
   --  Test seam: how many cleanup workers the orphan reaper has launched.
   --  Written by the reaper task alone.
   Test_Cleanup_Launches : Natural := 0;
   pragma Atomic (Test_Cleanup_Launches);
   --  How long a cancelled worker has to exit before it is killed, in
   --  milliseconds. Test seam: the suite shortens it for a test whose
   --  helpers never notice their cancellation; read by the reaper task too.
   Default_Cancel_Grace_Milliseconds : constant := 2_000;
   Test_Cancel_Grace_Milliseconds : Natural := Default_Cancel_Grace_Milliseconds;
   pragma Atomic (Test_Cancel_Grace_Milliseconds);

   --  One process this package started and watches: the job's helper, or the
   --  cleanup worker that removes a transport the reaper could not.
   type Supervised_Process is record
      Handle         : Hostkit.Spawn.Process_Handle := Hostkit.Spawn.Invalid_Process;
      Started        : Boolean := False;
      Started_At     : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
      --  It has ended and its handle is released.
      Finished       : Boolean := False;
      --  A stop was asked for, and whether it reached the process.
      Stop_Requested : Boolean := False;
      Terminated     : Boolean := False;
      Stop_Retry_At  : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
   end record;

   type State;
   type State_Access is access State;
   type State is record
      References : Positive := 1;
      Directory  : Files.Types.UString;
      Identity   : Files.Types.UString;
      Owner      : Files.Jobs.Transports.Lease;
      --  Held while the helper is to wait (Set_Paused).
      Pause      : Hostkit.Lease_Files.Lease;
      Helper     : Supervised_Process;
      Detached   : Boolean := False;
      Cancelled  : Boolean := False;
      Cancel_At  : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
      Cleanup    : Supervised_Process;
      Cleanup_Retry_At : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
      Cleanup_Failures : Natural := 0;
      Next       : State_Access;
   end record;

   type Session is new Ada.Finalization.Controlled with record
      Shared : State_Access;
   end record;
   overriding procedure Adjust (Job : in out Session);
   overriding procedure Finalize (Job : in out Session);
end Files.Jobs.Process;
