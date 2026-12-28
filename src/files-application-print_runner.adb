with Ada.Containers.Ordered_Maps;
with Files.Application.Background_Slots;
with Files.Diagnostics;
with Files.Printing;

package body Files.Application.Print_Runner is
   use Files.Print_Types;

   function Ask (Path : String; Kind : Print_Kind) return Answer is
     (Printers => Files.Printing.Find_Printers, Pages => Files.Printing.Count_Pages (Path, Kind));

   function No_Answer return Answer is ((others => <>));

   --  Every answer is handed out once: the model keeps it.
   function Always (Value : Answer) return Boolean is
      pragma Unreferenced (Value);
   begin
      return True;
   end Always;

   package Question_Slots is new Files.Application.Background_Slots
     (Parameters  => Print_Kind,
      Result      => Answer,
      Work        => Ask,
      Failed      => No_Answer,
      Handed_Once => Always);

   procedure Poll_Question
     (Owner : Window_Key;
      Path  : String;
      Kind  : Print_Kind;
      Value : out Answer;
      Ready : out Boolean)
   is
      Asked : Boolean;
   begin
      Question_Slots.Take (Owner, Path, Kind, Value, Ready, Asked);
      if not Asked then
         Question_Slots.Request (Owner, Path, Kind);
      end if;
   end Poll_Question;

   type Job_State is record
      Ended   : Boolean := False;
      Outcome : Print_Outcome := Print_Refused;
   end record;

   package Job_Maps is new Ada.Containers.Ordered_Maps (Window_Key, Job_State);

   --  The windows' jobs under way or ended and not taken yet.
   protected Jobs is
      procedure Look (Owner : Window_Key; Known : out Boolean; State : out Job_State);
      procedure Finish (Owner : Window_Key; Outcome : Print_Outcome);
      procedure Forget (Owner : Window_Key);
   private
      States : Job_Maps.Map;
   end Jobs;

   protected body Jobs is
      --  A job not known yet is from now on; one that ended is taken.
      procedure Look (Owner : Window_Key; Known : out Boolean; State : out Job_State) is
         Place : Job_Maps.Cursor := States.Find (Owner);
      begin
         Known := Job_Maps.Has_Element (Place);
         State := (if Known then Job_Maps.Element (Place) else (others => <>));
         if not Known then
            States.Insert (Owner, State);
         elsif State.Ended then
            States.Delete (Place);
         end if;
      end Look;

      procedure Finish (Owner : Window_Key; Outcome : Print_Outcome) is
      begin
         if States.Contains (Owner) then
            States.Replace (Owner, (Ended => True, Outcome => Outcome));
         end if;
      end Finish;

      procedure Forget (Owner : Window_Key) is
      begin
         States.Exclude (Owner);
      end Forget;
   end Jobs;

   --  Waits for one job. Counted as a read, so files closed meanwhile ends
   --  at once and leaves the process printing it to go on.
   task type Waiter is
      entry Begin_Job (Owner : Window_Key; Job : Print_Job);
   end Waiter;

   type Waiter_Access is access Waiter;

   task body Waiter is
      Mine    : Window_Key;
      Given   : Print_Job;
      Outcome : Print_Outcome := Print_Refused;
   begin
      accept Begin_Job (Owner : Window_Key; Job : Print_Job) do
         Mine := Owner;
         Given := Job;
      end Begin_Job;
      Reader_Work.Start_Read;
      Outcome := Files.Printing.Print (Given);
      Reader_Work.End_Read;
      Jobs.Finish (Mine, Outcome);
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Application.Print_Runner");
         Jobs.Finish (Mine, Print_Refused);
   end Waiter;

   procedure Poll_Job
     (Owner   : Window_Key;
      Job     : Print_Job;
      Outcome : out Print_Outcome;
      Ready   : out Boolean)
   is
      Known : Boolean;
      State : Job_State;
   begin
      Jobs.Look (Owner, Known, State);
      Outcome := State.Outcome;
      Ready := State.Ended;
      if not Known then
         declare
            Started : constant Waiter_Access := new Waiter;
         begin
            Started.Begin_Job (Owner, Job);
         end;
      end if;
   end Poll_Job;

   procedure Release (Owner : Window_Key) is
   begin
      Question_Slots.Release (Owner);
      Jobs.Forget (Owner);
   end Release;

end Files.Application.Print_Runner;
