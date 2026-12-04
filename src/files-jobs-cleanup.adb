with Files.Protocol_Names;
with Files.Diagnostics;
with Files.IO.Fs_Primitives;

with Files.Jobs.Context;
with Files.Jobs.Storage;
with Files.Jobs.Transports;
with Hostkit.Fs;

package body Files.Jobs.Cleanup is
   use type Files.Jobs.Transports.Claim_Outcome;

   function Backoff_Delay
     (Attempt             : Positive;
      Initial_Retry_Delay : Duration;
      Maximum_Retry_Delay : Duration) return Duration
   is
      Wait  : Duration := Duration'Max (0.0, Initial_Retry_Delay);
      Limit : constant Duration := Duration'Max (Wait, Maximum_Retry_Delay);
   begin
      for Pass in 2 .. Attempt loop
         exit when Wait >= Limit;
         Wait := Duration'Min (Limit, Wait * 2.0);
      end loop;
      return Wait;
   end Backoff_Delay;

   function Run
     (Directory           : String;
      Expected_Identity   : String;
      Attempt_Limit       : Positive := Default_Attempt_Limit;
      Initial_Retry_Delay : Duration := Default_Initial_Retry_Delay;
      Maximum_Retry_Delay : Duration := Default_Maximum_Retry_Delay;
      Unreadable          : Unreadable_Records := Discard_On_Last_Attempt)
      return Cleanup_Outcome
   is
      Stages      : constant String := Hostkit.Fs.Join (Directory, Files.Protocol_Names.Stages_Directory);
      Claim       : Files.Jobs.Transports.Lease;
      Have_Claim  : Boolean := False;

      function Directory_Gone return Boolean is
      begin
         return Files.IO.Fs_Primitives.Entry_Is_Absent (Directory);
      exception
         when Swallowed : others =>
            Files.Diagnostics.Note (Swallowed, "Files.Jobs.Cleanup");
            return False;
      end Directory_Gone;
   begin
      for Attempt in 1 .. Attempt_Limit loop
         if not Have_Claim then
            declare
               Outcome : constant Files.Jobs.Transports.Claim_Outcome :=
                 Files.Jobs.Transports.Claim_Abandoned
                   (Directory, Expected_Identity, Claim);
            begin
               Have_Claim := Outcome = Files.Jobs.Transports.Claim_Acquired;
               if Outcome = Files.Jobs.Transports.Claim_Busy then
                  return Cleanup_Busy;
               elsif Outcome = Files.Jobs.Transports.Claim_Refused then
                  return (if Directory_Gone then Cleanup_Removed else Cleanup_Refused);
               elsif Outcome = Files.Jobs.Transports.Claim_Unrecoverable then
                  return Cleanup_Unrecoverable;
               end if;
            end;
         end if;

         --  A temporarily unreadable transport is retryable, but no contents
         --  are inspected and no pathname is removed until both its marker and
         --  the retained root identity validate.
         if Have_Claim and then not Files.Jobs.Transports.Holds (Claim, Directory) then
            --  The pathname or marker changed after acquisition. Drop the
            --  stale claim and classify the current entry on the next pass.
            Files.Jobs.Transports.Release (Claim);
            Have_Claim := False;
         end if;
         if Have_Claim and then Files.Jobs.Transports.Matches
           (Directory, Expected_Identity)
         then
            Files.Jobs.Context.Clean_Stages
              (Directory, Claim,
               Discard_Unreadable =>
                 Unreadable = Discard_On_Last_Attempt and then Attempt = Attempt_Limit);
            if Files.IO.Fs_Primitives.Entry_Is_Absent (Stages) then
               begin
                  if not Files.Jobs.Transports.Retire (Claim, Directory) then
                     return Cleanup_Failed;
                  end if;
                  --  Windows refuses to remove a directory containing the open
                  --  lease handle. The identity-bound mutation remains the
                  --  authority boundary after this handle is closed. A durable
                  --  retiring marker keeps a late helper from joining then.
                  Files.Jobs.Transports.Release (Claim);
                  Have_Claim := False;
                  if Files.Jobs.Storage.Delete_Transport_Entry (Directory, Expected_Identity)
                    and then Directory_Gone
                  then
                     return Cleanup_Removed;
                  end if;
               exception
                  when Swallowed : others =>
                     Files.Diagnostics.Note (Swallowed, "Files.Jobs.Cleanup");
               end;
            end if;
         end if;
         exit when Directory_Gone or else Attempt = Attempt_Limit;
         delay Duration (Backoff_Delay (Attempt, Initial_Retry_Delay, Maximum_Retry_Delay) * Delay_Scale);
      end loop;
      return (if Directory_Gone then Cleanup_Removed else Cleanup_Failed);
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Jobs.Cleanup");
         return Cleanup_Failed;
   end Run;
end Files.Jobs.Cleanup;
