with Files_Suite.Support.Guards;
separate (Files_Suite.Recovery)
   procedure Test_Transport_Lease_Claims (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Active          : aliased Files.Jobs.Process.Session;
      Active_Path     : Files.Types.UString;
      Missing_Lease_Path : Files.Types.UString;
      Missing_Lease_Report : constant String := Join (Root, "missing-lease-transport");
      --  Resets Active and removes the fixture, on failure too.
      Jobs : Files_Suite.Support.Guards.Process_Jobs_Guard (Active'Access);
      --  Restores the temporary directory, on failure too.
      Environment : Files_Suite.Support.Guards.Environment_Guard;
   begin
      Reset_Root;
      Use_Private_Temp (Environment);
      Files.Jobs.Process.Reserve (Active);
      Active_Path := To_Unbounded_String (Files.Jobs.Process.Path (Active, ""));

      Create_Abandoned_Transport (Missing_Lease_Report, Missing_Lease_Path);
      Files_Suite.Support.Guards.Track (Jobs, Missing_Lease_Path);
      declare
         Lease_Path : constant String := Join (To_String (Missing_Lease_Path), ".files-job-owner");
         Identity : constant String := Files.Jobs.Transports.Recorded_Identity
           (To_String (Missing_Lease_Path));
         Claim : Files.Jobs.Transports.Lease;
      begin
         Ada.Directories.Delete_File (Lease_Path);
         Assert
           (Files.Jobs.Transports.Claim_Abandoned (To_String (Missing_Lease_Path), Identity, Claim) =
              Files.Jobs.Transports.Claim_Unrecoverable,
            "a missing lease is reported as terminal and its transport is preserved: reported unrecoverable");
         Assert
           (Files.Jobs.Scavenger.Run (Wait_For_Grace => False),
            "a missing lease is reported as terminal and its transport is preserved: scavenger completes");
         Assert
           (Ada.Directories.Exists (To_String (Missing_Lease_Path)),
            "a missing lease is reported as terminal and its transport is preserved: transport kept");
         Write_Binary_File (Lease_Path, "");
         Assert
           (Files.Jobs.Scavenger.Run (Wait_For_Grace => False)
            and then Ada.Directories.Exists (To_String (Missing_Lease_Path)),
            "a replacement lease cannot make a missing original safe to reclaim");
      end;
      declare
         Active_Identity : constant String :=
           Files.Jobs.Transports.Recorded_Identity (To_String (Active_Path));
         Claim : Files.Jobs.Transports.Lease;
      begin
         Assert
           (Active_Identity /= "",
            "lease claims distinguish a live owner from invalid identity input: identity recorded");
         Assert
           (Files.Jobs.Transports.Claim_Abandoned (To_String (Active_Path), Active_Identity, Claim) =
              Files.Jobs.Transports.Claim_Busy,
            "lease claims distinguish a live owner from invalid identity input: live owner busy");
         Assert
           (Files.Jobs.Transports.Claim_Abandoned (To_String (Active_Path), "wrong identity", Claim) =
              Files.Jobs.Transports.Claim_Refused,
            "lease claims distinguish a live owner from invalid identity input: wrong identity refused");
      end;
      if Hostkit.Host.Current = Hostkit.Host.Windows then
         --  A held lease is locked and hidden there: it cannot be replaced.
         Skip ("Test_Transport_Lease_Claims", "a held lease file cannot be replaced here");
      else
         declare
            Replacement_Job : Files.Jobs.Process.Session;
            Directory : Files.Types.UString;
            Identity : Files.Types.UString;
            Claim : Files.Jobs.Transports.Lease;
         begin
            Files.Jobs.Process.Reserve (Replacement_Job);
            Directory := To_Unbounded_String
              (Files.Jobs.Process.Path (Replacement_Job, ""));
            Identity := To_Unbounded_String
              (Files.Jobs.Transports.Recorded_Identity (To_String (Directory)));
            Ada.Directories.Delete_File
              (Join (To_String (Directory), ".files-job-owner"));
            Write_Binary_File
              (Join (To_String (Directory), ".files-job-owner"), "substitute lease");
            Assert
              (Files.Jobs.Transports.Claim_Abandoned
                 (To_String (Directory), To_String (Identity), Claim) =
                   Files.Jobs.Transports.Claim_Unrecoverable
               and then Ada.Directories.Exists (To_String (Directory)),
               "a new inode at the lease pathname cannot claim a live job");
            Files.Jobs.Process.Reset (Replacement_Job);
            Remove_Transport_Fixture (Directory);
         end;
         declare
            Directory : Files.Types.UString;
            Identity : Files.Types.UString;
            Owner : Files.Jobs.Transports.Lease;
         begin
            Files.Jobs.Transports.Create (Directory, Identity, Owner);
            Assert
              (Files.Jobs.Transports.Holds (Owner, To_String (Directory)),
               "a newly created transport holds its published lease");
            Ada.Directories.Delete_File
              (Join (To_String (Directory), ".files-job-owner"));
            Write_Binary_File
              (Join (To_String (Directory), ".files-job-owner"), "substitute lease");
            Assert
              (not Files.Jobs.Transports.Holds (Owner, To_String (Directory)),
               "a held lock does not authorize stage cleanup after lease replacement");
            Files.Jobs.Transports.Release (Owner);
            Remove_Transport_Fixture (Directory);
         end;
      end if;
      Files_Suite.Support.Guards.Release (Jobs);
   end Test_Transport_Lease_Claims;
