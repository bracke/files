with Files.File_System.Testing;
with Files.File_System.Recovery_Registry;
with Ada.Exceptions;
with Hostkit.Locks;
with Files.Protocol_Names;
with Files_Suite.Support.Guards;
with Files_Suite.Support.Timing;
separate (Files_Suite.Operations)
   --  Every change to the recovery registry takes its lock, so two processes
   --  never act on one slot at once: one could otherwise delete a slot the
   --  other had just reclaimed under the same name, and that one's record --
   --  and the Undo depending on it -- failed. A sweep started while someone
   --  else holds the lock waits for it, and goes ahead once it is let go.
   procedure Test_Registry_Changes_Wait_For_Its_Lock (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Hostkit.Locks.Lock_Outcome;
      Test_Temp   : constant String := Ada.Environment_Variables.Value ("FILES_TEST_TEMP", Root & "_temp");
      Environment : Files_Suite.Support.Guards.Environment_Guard;
      Registry    : constant String := Join (Join (Join (Test_Temp, "data"), "files"), "recovery-index");
      Held        : Hostkit.Locks.Lock;
      --  Whether Held is taken: only a lock taken is let go.
      Holding     : Boolean := False;

      --  Whether the sweeper has started, whether the sweep returned, and what
      --  it raised if it did not: a sweep that raised has not gone ahead.
      protected Sweep_State is
         procedure Start;
         function Started return Boolean;
         procedure Finish;
         procedure Fail (Raised : Ada.Exceptions.Exception_Occurrence);
         function Finished return Boolean;
         function Failure return String;
      private
         Running : Boolean := False;
         Done    : Boolean := False;
         Failed  : Unbounded_String;
      end Sweep_State;

      protected body Sweep_State is
         procedure Start is
         begin
            Running := True;
         end Start;

         function Started return Boolean is (Running);

         procedure Finish is
         begin
            Done := True;
         end Finish;

         procedure Fail (Raised : Ada.Exceptions.Exception_Occurrence) is
         begin
            Failed := To_Unbounded_String
              (Ada.Exceptions.Exception_Name (Raised) & ": " & Ada.Exceptions.Exception_Message (Raised));
            Done := True;
         end Fail;

         function Finished return Boolean is (Done);

         function Failure return String is (To_String (Failed));
      end Sweep_State;
   begin
      if not Ada.Environment_Variables.Exists ("FILES_TEST_TEMP") then
         Files_Suite.Support.Guards.Save (Environment, "FILES_TEST_TEMP");
         Ada.Environment_Variables.Set ("FILES_TEST_TEMP", Test_Temp);
      end if;
      Reset_Root;
      Ada.Directories.Create_Path (Registry);
      Files.File_System.Testing.Watch_Registry_Waits (True);
      Holding := Hostkit.Locks.Acquire
        (Join (Registry, Files.Protocol_Names.Recovery_Registry_Lock),
         Hostkit.Locks.Lock_Exclusive, Wait => False, Item => Held) = Hostkit.Locks.Lock_Ok;
      Assert (Holding, "the test holds the registry lock");
      declare
         task Sweeper;

         task body Sweeper is
         begin
            Sweep_State.Start;
            Files.File_System.Recovery_Registry.Sweep_Recovery_Registry;
            Sweep_State.Finish;
         exception
            when Raised : others =>
               Sweep_State.Fail (Raised);
         end Sweeper;

         Ran              : Boolean;
         Waited           : Boolean;
         Taken_While_Held : Natural;
      begin
         --  The sweep says when it finds the lock held and is about to wait
         --  for it, and again once that wait took the lock (the registry's
         --  wait hook): no delay decides either. The lock is the test's
         --  until it lets go, so a wait that took it took it after; a sweep
         --  that saw the lock held and went ahead without it (its blocking
         --  wait refused or gone) never reports the lock taken.
         for Attempt in Files_Suite.Support.Timing.Polling loop
            exit when Files.File_System.Testing.Registry_Waits > 0 or else Sweep_State.Finished;
         end loop;
         Ran := Sweep_State.Started;
         Waited := Files.File_System.Testing.Registry_Waits > 0;
         Taken_While_Held := Files.File_System.Testing.Registry_Waits_Taken;
         --  Let go before asserting: a failed assertion here would otherwise
         --  wait, leaving the block, for a sweeper blocked on the lock.
         Hostkit.Locks.Release (Held);
         Holding := False;
         for Attempt in Files_Suite.Support.Timing.Polling loop
            exit when Sweep_State.Finished;
         end loop;
         Assert (Ran, "the sweeper task started");
         Assert (Waited, "a registry sweep waits while another holds the registry's lock");
         Assert (Taken_While_Held = 0, "no wait took the lock while the test held it");
         Assert (Sweep_State.Finished, "and goes ahead once the lock is let go");
         Assert (Files.File_System.Testing.Registry_Waits_Taken = Files.File_System.Testing.Registry_Waits,
                 "the sweep went ahead holding the lock its wait took, never without it");
         Assert (Sweep_State.Failure = "", "the sweep raised nothing: " & Sweep_State.Failure);
      end;
      Files.File_System.Testing.Watch_Registry_Waits (False);
   exception
      when others =>
         Files.File_System.Testing.Watch_Registry_Waits (False);
         if Holding then
            Hostkit.Locks.Release (Held);
         end if;
         raise;
   end Test_Registry_Changes_Wait_For_Its_Lock;
