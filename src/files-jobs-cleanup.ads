--  Bounded cleanup for one validated helper transport.
package Files.Jobs.Cleanup is
   --  What becomes of a private stage record that still cannot be read:
   --  discarded once the call's last attempt has failed to read it, or kept
   --  for a later cleanup.
   type Unreadable_Records is (Discard_On_Last_Attempt, Keep_Unreadable);

   type Cleanup_Outcome is
     (Cleanup_Removed, Cleanup_Busy, Cleanup_Refused,
      Cleanup_Unrecoverable, Cleanup_Failed);

   --  How many cleanup passes Run makes by default.
   Default_Attempt_Limit : constant Positive := 8;

   --  Run's default wait after its first failed pass, before
   --  Retry_Delay_Scale; it doubles with each pass after.
   Default_Initial_Retry_Delay : constant Duration := 0.25;

   --  Run's default cap on that doubling wait, before Retry_Delay_Scale.
   Default_Maximum_Retry_Delay : constant Duration := 4.0;

   --  Retry guarded stage and transport removal without waiting forever.
   --  Every pass claims the abandoned transport before inspecting or deleting
   --  contents; a live owner or unsafe candidate is never cleaned. The lease
   --  is released just before identity-bound root removal on Windows, then
   --  reacquired before any later cleanup pass.
   --  @param Directory Validated helper transport pathname.
   --  @param Expected_Identity Identity recorded when the transport was created.
   --  @param Attempt_Limit Maximum cleanup passes before returning.
   --  @param Initial_Retry_Delay Delay after the first unsuccessful pass.
   --  @param Maximum_Retry_Delay Upper bound for exponential retry delays.
   --  @param Unreadable Whether exhausting this call's retry budget may
   --  discard an unreadable private stage record (Discard_On_Last_Attempt).
   --  @return Removed only when the transport pathname no longer exists.
   function Run
     (Directory           : String;
      Expected_Identity   : String;
      Attempt_Limit       : Positive := Default_Attempt_Limit;
      Initial_Retry_Delay : Duration := Default_Initial_Retry_Delay;
      Maximum_Retry_Delay : Duration := Default_Maximum_Retry_Delay;
      Unreadable          : Unreadable_Records := Discard_On_Last_Attempt)
      return Cleanup_Outcome;

   --  The factor the waits after a failed cleanup are multiplied by: Run's
   --  backoff here, and the reaper's wait before it starts another cleanup
   --  worker (Jobs.Process). 1.0 in the program; a test suite shortens the
   --  waits (through Cleanup.Testing), in the helpers it starts too.
   --
   --  @return The factor, 1.0 unless a test suite set another.
   function Retry_Delay_Scale return Duration;

   --  How long the reaper waits after a cleanup worker failed before it
   --  starts another (Jobs.Process), before Retry_Delay_Scale.
   Reaper_Retry_Wait : constant Duration := 2.0;

private

   --  The wait after Run's Attempt-th failed pass, before Retry_Delay_Scale:
   --  Initial_Retry_Delay (at least 0.0) doubling with each pass, capped at
   --  Maximum_Retry_Delay (or the initial delay, if that is larger).
   --
   --  @param Attempt Which failed pass the wait follows, from 1.
   --  @param Initial_Retry_Delay The wait after the first.
   --  @param Maximum_Retry_Delay The longest wait.
   --  @return The wait.
   function Backoff_Delay
     (Attempt             : Positive;
      Initial_Retry_Delay : Duration;
      Maximum_Retry_Delay : Duration) return Duration;

   --  Retry_Delay_Scale's answer. Set once as a process starts, before any
   --  cleanup runs; read by the reaper task, so atomic.
   Delay_Scale : Duration := 1.0 with Atomic;

   function Retry_Delay_Scale return Duration is (Delay_Scale);

end Files.Jobs.Cleanup;
