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

      --  Whether the sweeper has started, whether the sweep returned, and what
      --  it raised if it did not: a sweep that raised has not gone ahead.
      protected Sweep_State is
         procedure Start;
         function Started return Boolean;
         procedure Finish;
         procedure Let_Go;
         function Finished_After_Release return Boolean;
         procedure Fail (Raised : Ada.Exceptions.Exception_Occurrence);
         function Finished return Boolean;
         function Failure return String;
      private
         Running : Boolean := False;
         Done    : Boolean := False;
         Release : Boolean := False;
         After   : Boolean := False;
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
            After := Release;
         end Finish;

         --  Noted before the lock is let go: a sweep that finishes before
         --  this ran unlocked.
         procedure Let_Go is
         begin
            Release := True;
         end Let_Go;

         function Finished_After_Release return Boolean is (After);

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
      Assert
        (Hostkit.Locks.Acquire
           (Join (Registry, Files.Protocol_Names.Recovery_Registry_Lock),
            Hostkit.Locks.Lock_Exclusive, Wait => False, Item => Held) = Hostkit.Locks.Lock_Ok,
         "the test holds the registry lock");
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

         Ran    : Boolean;
         Waited : Boolean;
      begin
         --  The sweep says when it finds the lock held and is about to wait
         --  for it (the registry's wait hook): no fixed delay decides it.
         --  Once it waits, it cannot finish while the lock is held.
         for Attempt in Files_Suite.Support.Timing.Polling loop
            exit when Files.File_System.Testing.Registry_Waits > 0 or else Sweep_State.Finished;
         end loop;
         Ran := Sweep_State.Started;
         --  A sweep that saw the lock held but then went ahead without it
         --  (its blocking wait refused or gone) would finish while the lock
         --  is still held: give it a moment to, before letting go.
         if Files.File_System.Testing.Registry_Waits > 0 then
            delay Files_Suite.Support.Timing.Seconds (Files_Suite.Support.Timing.Scaled (0.2));
         end if;
         Waited := Files.File_System.Testing.Registry_Waits > 0 and then not Sweep_State.Finished;
         Sweep_State.Let_Go;
         --  Let go before asserting: a failed assertion here would otherwise
         --  wait, leaving the block, for a sweeper blocked on the lock.
         Hostkit.Locks.Release (Held);
         for Attempt in Files_Suite.Support.Timing.Polling loop
            exit when Sweep_State.Finished;
         end loop;
         Assert (Ran, "the sweeper task started");
         Assert (Waited, "a registry sweep waits while another holds the registry's lock");
         Assert (Sweep_State.Finished, "and goes ahead once the lock is let go");
         Assert (Sweep_State.Finished_After_Release,
                 "the sweep finished only after the lock was let go, never while it was held");
         Assert (Sweep_State.Failure = "", "the sweep raised nothing: " & Sweep_State.Failure);
      end;
      Files.File_System.Testing.Watch_Registry_Waits (False);
   exception
      when others =>
         Files.File_System.Testing.Watch_Registry_Waits (False);
         Hostkit.Locks.Release (Held);
         raise;
   end Test_Registry_Changes_Wait_For_Its_Lock;
