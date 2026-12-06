package Files.Jobs.Process.Testing is
   --  Model the state left by a failed first termination request so the public
   --  nonblocking poll path can exercise its retry against a real helper.
   --  @param Job Running helper session to place at its stop-retry deadline.
   procedure Simulate_Failed_Stop (Job : Session);

   --  Release the owner in tests that exercise abandoned-transport cleanup.
   --  @param Job Reserved transport whose lease is relinquished.
   procedure Release_Owner (Job : Session);

   --  Make the next Launch fail as a refused spawn does (a process limit).
   procedure Refuse_Next_Launch;

   --  @return How many times the orphan reaper has tried to remove a
   --    released transport itself, so a test can wait for that attempt.
   function Removal_Attempts return Natural;

   --  @return How long the orphan reaper waits after a cleanup worker
   --    failed before it starts another (Process.Cleanup_Retry_Delay), in
   --    seconds, scaled as the suite runs it.
   function Reaper_Retry_Delay return Duration;

   --  @return How many cleanup workers the orphan reaper has launched, so a
   --    test can tell that shutdown launched none.
   function Cleanup_Launches return Natural;

   --  Disarm a refusal that no Launch consumed, so it cannot leak into the
   --  next test.
   procedure Clear_Refusal;

   --  Give a cancelled helper this long to exit before it is killed, rather
   --  than two seconds, until Restore_Cancel_Grace: for a test whose helpers
   --  never notice their cancellation.
   --
   --  @param Milliseconds The grace.
   procedure Shorten_Cancel_Grace (Milliseconds : Natural);

   --  A cancelled helper gets its two seconds again.
   procedure Restore_Cancel_Grace;

   --  @return How long a cancelled helper has to exit, in seconds.
   function Cancel_Grace return Duration;

   --  Launch a reserved job's helper in Mode on a request written by hand
   --  (the suite's blocked helper).
   --  @param Job Reserved session to launch.
   --  @param Mode Internal helper command identifying its request format.
   procedure Launch (Job : in out Session; Mode : String);
end Files.Jobs.Process.Testing;
