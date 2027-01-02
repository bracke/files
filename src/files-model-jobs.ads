with Ada.Real_Time;
with Files.Jobs.Process;

--  The window's helper jobs: the modal operation (Files.Job_Drivers.Operation) with
--  its progress and deferred journal merge, and the nonmodal directory read
--  (Files.Refresh), whether helpers run at all, and which modal job a
--  window runs. A child of its own so Files.Model's spec need not name the
--  helper sessions; End_Foreground_Job ends either modal job.
package Files.Model.Jobs is

   --  Select helper execution for a live window; headless callers can step synchronously.
   --  @param Model Window model to configure before starting a paste.
   --  @param Enabled Whether filesystem actions run on helper processes.
   procedure Set_Background_Transfers (Model : in out Window_Model; Enabled : Boolean);

   --  Return whether filesystem actions use helpers.
   --  @param Model Window model to inspect.
   --  @return True when background transfers are enabled.
   function Background_Transfers (Model : Window_Model) return Boolean;

   --  @param Model Window to inspect.
   --  @return The modal job it runs, if any.
   function Foreground_Job (Model : Window_Model) return Foreground_Job_Kind;

   --  @param Model Window to inspect.
   --  @return True while a paste or an operation runs modally.
   function Foreground_Job_Is_Active (Model : Window_Model) return Boolean;

   --  End the modal job, whichever it is: its helper handles are released
   --  (a helper still running is stopped and reaped by Files.Jobs.Process)
   --  and its state forgotten.
   --
   --  @param Model Window to update.
   procedure End_Foreground_Job (Model : in out Window_Model);

   --  What the progress overlay shows of the modal job.
   type Foreground_Progress is record
      --  Writes finished and to do: an operation is one step.
      Done      : Natural := 0;
      Total     : Natural := 0;
      --  The item being written, or the folder an operation runs in.
      Name      : UString;
      --  A paste that moves rather than copies.
      Moving    : Boolean := False;
      --  An operation's command caption key; empty for a paste.
      Label_Key : UString;
      --  It waits where it is (Set_Paused).
      Paused    : Boolean := False;
      --  How many pastes begin after it.
      Waiting   : Natural := 0;
      --  Bytes a paste has copied, of how many in all (0 while unknown),
      --  and how many a second; all 0 for what copies none.
      Copied         : Long_Long_Integer := 0;
      Bytes_Total    : Long_Long_Integer := 0;
      Bytes_A_Second : Long_Long_Integer := 0;
   end record;

   --  @param Model Window to inspect.
   --  @return Its modal job's progress (all zero with no job).
   function Foreground_Progress_Of (Model : Window_Model) return Foreground_Progress;

   --  Note that the modal job waits, or goes on. What tells its helper is
   --  Files.Job_Drivers.Foreground.
   --
   --  @param Model Window running a modal job; nothing without one.
   --  @param Paused Whether it waits.
   procedure Set_Paused (Model : in out Window_Model; Paused : Boolean);

   --  @param Model Window to inspect.
   --  @return Whether its modal job waits.
   function Is_Paused (Model : Window_Model) return Boolean;

   --  Run Job as the window's modal operation: it owns the input and shows
   --  progress under Label_Key until End_Foreground_Job.
   --
   --  @param Model Window to update; it runs no other modal job.
   --  @param Job The operation's started helper session.
   --  @param Label_Key Localized command caption for the progress overlay.
   procedure Begin_Operation_Job
     (Model : in out Window_Model; Job : Files.Jobs.Process.Session; Label_Key : String);

   --  @param Model Window to inspect.
   --  @return The modal operation's helper session; inactive for a paste.
   function Background_Operation (Model : Window_Model) return Files.Jobs.Process.Session;

   --  Wait for the modal operation's finished helper's history journal, not
   --  readable yet, until Deadline (Files.Job_Drivers.Operation). Forgotten with
   --  the job: End_Foreground_Job, a new modal job, or the window going.
   --
   --  @param Model Window running a modal operation.
   --  @param Deadline When the journal is given up if still unreadable.
   procedure Defer_Operation_Merge (Model : in out Window_Model; Deadline : Ada.Real_Time.Time);

   --  @param Model Window to inspect.
   --  @return True while its modal operation's journal is waited for.
   function Operation_Merge_Deferred (Model : Window_Model) return Boolean;

   --  @param Model Window to inspect.
   --  @return When that wait ends; meaningful while Operation_Merge_Deferred.
   function Operation_Merge_Deadline (Model : Window_Model) return Ada.Real_Time.Time;

   --  @param Model Window whose nonmodal directory-read session to replace.
   --  @param Job Shared helper session, or empty to cancel the pending read.
   --  Transport changes do not change the visible model revision, but a
   --  search still going on (Filtering.Note_Search_Running) ends with its job.
   procedure Set_Background_Refresh (Model : in out Window_Model; Job : Files.Jobs.Process.Session);

   --  @param Model Window owning a nonmodal directory-read helper.
   --  @return Shared refresh session, or an empty session.
   function Background_Refresh (Model : Window_Model) return Files.Jobs.Process.Session;

end Files.Model.Jobs;
