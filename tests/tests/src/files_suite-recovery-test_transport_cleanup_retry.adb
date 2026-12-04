with Files.Jobs.Cleanup;
with Files.Jobs.Cleanup.Testing;
with Files.File_System.Permissions.Testing;
with Files_Suite.Support.Timing;
with Files_Suite.Support.Disk;
separate (Files_Suite.Recovery)
   procedure Test_Transport_Cleanup_Retry (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Job       : Files.Jobs.Process.Session;
      Transport : Files.Types.UString;
      Result    : Files.File_System.Mutation_Result;

      procedure Restore is
      begin
         if Length (Transport) > 0 and then Ada.Directories.Exists (To_String (Transport)) then
            Result := Files.File_System.Permissions.Testing.Set_Permissions (To_String (Transport), 8#700#);
            Project_Tools.Files.Delete_Tree (To_String (Transport));
         end if;
      end Restore;
   begin
      --  The waits between retries Run makes by default (its defaults are
      --  these constants), before the suite's scale: 0.25 s after the first
      --  failed pass, doubling to the 4 s cap and held there, and 2 s
      --  before the reaper starts another worker. A retry that stopped
      --  waiting would busy-loop on a transport that cannot go yet.
      declare
         type Waits is array (Positive range <>) of Duration;
         Expected : constant Waits := [0.25, 0.5, 1.0, 2.0, 4.0, 4.0, 4.0];
         Initial  : constant Duration := Files.Jobs.Cleanup.Default_Initial_Retry_Delay;
         Maximum  : constant Duration := Files.Jobs.Cleanup.Default_Maximum_Retry_Delay;
      begin
         Files_Suite.Support.Assert_Equal
           (Files.Jobs.Cleanup.Default_Attempt_Limit, 8, "Run makes eight passes by default");
         for Attempt in Expected'Range loop
            Assert (Files.Jobs.Cleanup.Testing.Backoff_Delay (Attempt, Initial, Maximum) = Expected (Attempt),
                    "the wait after failed pass" & Attempt'Image & " is" & Expected (Attempt)'Image & " s, not"
                    & Files.Jobs.Cleanup.Testing.Backoff_Delay (Attempt, Initial, Maximum)'Image);
         end loop;
         Assert (Files.Jobs.Cleanup.Testing.Backoff_Delay
                   (3, Initial_Retry_Delay => 5.0, Maximum_Retry_Delay => Maximum) = 5.0,
                 "an initial wait above the cap is kept, not cut");
         Assert (Files.Jobs.Cleanup.Testing.Backoff_Delay
                   (4, Initial_Retry_Delay => -1.0, Maximum_Retry_Delay => Maximum) = 0.0,
                 "a negative initial wait is none");
         Assert (Files.Jobs.Process.Testing.Reaper_Retry_Delay = 2.0 * Files.Jobs.Cleanup.Retry_Delay_Scale,
                 "the reaper waits 2 s, scaled as the suite runs, before another worker:"
                 & Files.Jobs.Process.Testing.Reaper_Retry_Delay'Image);
      end;

      --  Mode 0 is an empty DACL on Windows: a folder that refuses listing,
      --  and a file that refuses reading, to an elevated process too. POSIX
      --  root reads past mode 0.
      if Hostkit.Metadata.Mode_Bits_Are_Native and then Hostkit.Host.Is_Elevated then
         Files_Suite.Support.Skip ("Test_Transport_Cleanup_Retry", "an elevated process ignores mode 0");
         return;
      end if;
      --  The hard-link alias below goes in the test root.
      Reset_Root;

      Files.Jobs.Process.Reserve (Job);
      Transport := To_Unbounded_String (Files.Jobs.Process.Path (Job, ""));
      Write_Binary_File (Files.Jobs.Process.Path (Job, "ordinary-result"), "result");
      Result := Files.File_System.Permissions.Testing.Set_Permissions (To_String (Transport), 0);
      Assert (Result.Success, "prepare an unreadable ordinary transport");

      declare
         Attempts_Before : constant Natural := Files.Jobs.Process.Testing.Removal_Attempts;
         Launches_Before : constant Natural := Files.Jobs.Process.Testing.Cleanup_Launches;

         function Taken_Up return Boolean is
           (Files.Jobs.Process.Testing.Removal_Attempts /= Attempts_Before
            or else Files.Jobs.Process.Testing.Cleanup_Launches /= Launches_Before);
      begin
         --  Releasing the job hands the transport to the reaper. It cannot
         --  look into the unreadable transport, so it cannot tell whether
         --  stage records are there: it removes nothing itself then, but
         --  either tries the removal or starts a cleanup worker. Wait for
         --  that: it must fail on the unreadable transport, so the retry
         --  below is a real one.
         Files.Jobs.Process.Reset (Job);
         for Attempt in Files_Suite.Support.Timing.Polling loop
            exit when Taken_Up;
         end loop;
         Assert (Taken_Up, "the reaper takes the released transport up");
         Assert (Ada.Directories.Exists (To_String (Transport)),
                 "the initial ordinary transport removal is forced to fail");
      end;
      Result := Files.File_System.Permissions.Testing.Set_Permissions (To_String (Transport), 8#700#);
      Assert (Result.Success, "restore access for the cleanup retry");

      for Attempt in Files_Suite.Support.Timing.Polling loop
         exit when not Ada.Directories.Exists (To_String (Transport));
      end loop;
      Assert (not Ada.Directories.Exists (To_String (Transport)),
              "ordinary transport removal retries without a later job API call");

      Files.Jobs.Process.Reserve (Job);
      Transport := To_Unbounded_String (Files.Jobs.Process.Path (Job, ""));
      Files.Jobs.Process.Testing.Release_Owner (Job);
      declare
         Marker : constant String := Join (To_String (Transport), ".files-job-transport");
         Marker_Alias : constant String := Join (Root, "transport-marker-hardlink");
         Identity : Files.Types.UString;
         Read_Error : Boolean;
         Complete : Boolean;
      begin
         if Hostkit.Fs.Create_Hard_Link (Marker, Marker_Alias) then
            Files.Jobs.Transports.Inspect_Marker
              (To_String (Transport), Identity, Read_Error);
            Assert (not Read_Error, "marker inspection rejects a multiply-linked authority file: no read error");
            Files_Suite.Support.Assert_Equal
              (Length (Identity),
               0,
               "marker inspection rejects a multiply-linked authority file: no identity");
            Assert
              (Ada.Directories.Exists (To_String (Transport)),
               "marker inspection rejects a multiply-linked authority file: transport kept");
            Ada.Directories.Delete_File (Marker_Alias);
         else
            Files_Suite.Support.Disk.Link_Not_Made ("Test_Transport_Cleanup_Retry", Files_Suite.Support.Disk.Hard_Link);
         end if;
         Result := Files.File_System.Permissions.Testing.Set_Permissions (Marker, 0);
         Assert (Result.Success, "prepare a temporarily unreadable transport marker");
         Files.Jobs.Transports.Inspect_Marker (To_String (Transport), Identity, Read_Error);
         Assert (Read_Error and then Length (Identity) = 0,
                 "marker inspection distinguishes read failure from invalid data");
         Complete := Files.Jobs.Scavenger.Run (Wait_For_Grace => False);
         Assert (not Complete and then Ada.Directories.Exists (To_String (Transport)),
                 "scavenging retries an unreadable marker instead of skipping it");
         Result := Files.File_System.Permissions.Testing.Set_Permissions (Marker, 8#600#);
         Assert (Result.Success, "restore transport marker access");
         Complete := Files.Jobs.Scavenger.Run (Wait_For_Grace => False);
         Assert (Complete and then not Ada.Directories.Exists (To_String (Transport)),
                 "scavenging removes the transport after marker access returns");
      end;
      Files.Jobs.Process.Reset (Job);

      Files.Jobs.Process.Reserve (Job);
      Transport := To_Unbounded_String (Files.Jobs.Process.Path (Job, ""));
      Files.Jobs.Process.Testing.Release_Owner (Job);
      declare
         Lease_Path : constant String := Join (To_String (Transport), ".files-job-owner");
         Complete : Boolean;
      begin
         Result := Files.File_System.Permissions.Testing.Set_Permissions (Lease_Path, 0);
         Assert (Result.Success, "prepare a temporarily inaccessible transport lease");
         Complete := Files.Jobs.Scavenger.Run (Wait_For_Grace => False);
         Assert (not Complete and then Ada.Directories.Exists (To_String (Transport)),
                 "scavenging retries a lease access failure");
         Result := Files.File_System.Permissions.Testing.Set_Permissions (Lease_Path, 8#600#);
         Assert (Result.Success, "restore transport lease access");
         Complete := Files.Jobs.Scavenger.Run (Wait_For_Grace => False);
         Assert (Complete and then not Ada.Directories.Exists (To_String (Transport)),
                 "scavenging removes the transport after lease access returns");
      end;
      Files.Jobs.Process.Reset (Job);
   exception
      when others =>
         Restore;
         Files.Jobs.Process.Reset (Job);
         raise;
   end Test_Transport_Cleanup_Retry;
