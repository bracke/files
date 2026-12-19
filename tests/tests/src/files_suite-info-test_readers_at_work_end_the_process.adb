with Files.Application.Background_Slots;
with Files_Suite.Support.Timing;

separate (Files_Suite.Info)
   --  An off-thread reader's task is a library task the process waits for at
   --  its end: a read stuck in the host (a tree read of a folder on a hung
   --  network mount) kept the process alive after its last window closed.
   --  A reader counts itself while it reads, and Files.Main ends the process
   --  at once when one still is.
   procedure Test_Readers_At_Work_End_The_Process (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);

      protected Gate is
         procedure Open;
         procedure Note_Entered;
         function Entered return Boolean;
         entry Pass;
      private
         Is_Open    : Boolean := False;
         Was_Inside : Boolean := False;
      end Gate;

      protected body Gate is
         procedure Open is
         begin
            Is_Open := True;
         end Open;

         procedure Note_Entered is
         begin
            Was_Inside := True;
         end Note_Entered;

         function Entered return Boolean is (Was_Inside);

         entry Pass when Is_Open is
         begin
            null;
         end Pass;
      end Gate;

      --  A read that waits at the gate, as one stuck in the host would.
      function Stuck_Read (Path : String; Arguments : Natural) return Natural is
      begin
         Gate.Note_Entered;
         Gate.Pass;
         return Path'Length + Arguments;
      end Stuck_Read;

      function No_Result return Natural is (Natural'Last);
      function Succeeded (Value : Natural) return Boolean is (Value /= Natural'Last);

      package Slots is new Files.Application.Background_Slots
        (Parameters  => Natural,
         Result      => Natural,
         Work        => Stuck_Read,
         Failed      => No_Result,
         Handed_Once => Succeeded);

      Value : Natural;
      Ready : Boolean;
      Asked : Boolean;
   begin
      --  The rule Files.Main ends by.
      Assert (not Files.Application.Ends_At_Once (True, True, False), "all stopped, none reading: wait");
      Assert (Files.Application.Ends_At_Once (True, True, True), "a reader still reading: end at once");
      Assert (Files.Application.Ends_At_Once (False, True, False), "the reaper stuck: end at once");
      Assert (Files.Application.Ends_At_Once (True, False, False), "the helper running: end at once");

      --  A read an earlier test asked for may still be finishing.
      for Attempt in Files_Suite.Support.Timing.Polling loop
         exit when not Files.Application.Readers_At_Work;
      end loop;
      Assert (not Files.Application.Readers_At_Work, "no reader reads before the test");
      Slots.Request (1, "stuck", 1);
      --  Asked for as a window does, frame after frame: a request's wake is a
      --  conditional call, lost on a reader not yet waiting for it (this
      --  one's task has only just started), and the next Take wakes it again.
      for Attempt in Files_Suite.Support.Timing.Polling loop
         Slots.Take (1, "stuck", 1, Value, Ready, Asked);
         exit when Gate.Entered;
      end loop;
      Assert (Gate.Entered, "the reader started its read");
      Assert (Files.Application.Readers_At_Work, "a reader in its read is at work");
      Gate.Open;
      for Attempt in Files_Suite.Support.Timing.Polling loop
         Slots.Take (1, "stuck", 1, Value, Ready, Asked);
         exit when Ready;
      end loop;
      Assert (Ready, "the read finished once let through");
      for Attempt in Files_Suite.Support.Timing.Polling loop
         exit when not Files.Application.Readers_At_Work;
      end loop;
      Assert (not Files.Application.Readers_At_Work, "a reader done with its read is not at work");
   exception
      when others =>
         Gate.Open;
         raise;
   end Test_Readers_At_Work_End_The_Process;
