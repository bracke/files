with Ada.Real_Time;

--  Test-only access to the folder watch's private checks and pacing.
package Files.Refresh.Watch.Testing is

   --  Atomically claim a posted watch notification without acknowledging it,
   --  allowing a test to publish the next marker in the race window.
   --  @param Directory Watch transport directory containing the marker.
   --  @return True when a notification was claimed.
   function Claim_Notification (Directory : String) return Boolean;

   --  Return the path retained by a native-watch session.
   --  @param Job Watch session to inspect.
   --  @return Requested path, or empty when the session uses polling fallback.
   function Watch_Target (Job : Watch_Session) return String;

   --  Whether to refresh now for the watch. A change seen while the last
   --  refresh is too recent is owed, and a later call pays it, so the last
   --  write of a burst is always shown.
   --
   --  @param Pacer This window's pacing.
   --  @param Now The current time.
   --  @param Changed The watch reported a change since the last call.
   --  @return True when the caller should refresh now.
   function Watch_Refresh_Due
     (Pacer   : in out Watch_Pacer;
      Now     : Ada.Real_Time.Time;
      Changed : Boolean) return Boolean;

   --  Note a change the watch reported while a refresh is still running: it
   --  stays owed, and Watch_Refresh_Due pays it once that refresh is done
   --  (a read already under way may have listed the folder before it).
   --
   --  @param Pacer This window's pacing.
   --  @param Changed The watch reported a change.
   procedure Owe_Watch_Refresh (Pacer : in out Watch_Pacer; Changed : Boolean);

   --  Whether a timed re-read may run: after a failed load once per
   --  Load_Retry_Gap, otherwise always.
   --
   --  @param Pacer This window's pacing.
   --  @param Now The current time.
   --  @param Load_Failed The listing on screen failed to load.
   --  @return True when the caller may re-read.
   function Retry_Due
     (Pacer       : in out Watch_Pacer;
      Now         : Ada.Real_Time.Time;
      Load_Failed : Boolean) return Boolean;

end Files.Refresh.Watch.Testing;
