with Ada.Strings.Unbounded;
with Files.Model.Support;

package body Files.Model.Jobs is
   use Ada.Strings.Unbounded;

   procedure Set_Background_Transfers (Model : in out Window_Model; Enabled : Boolean) is
   begin
      Model.Background_Transfers_Value := Enabled;
   end Set_Background_Transfers;

   function Background_Transfers (Model : Window_Model) return Boolean is (Model.Background_Transfers_Value);

   function Foreground_Job (Model : Window_Model) return Foreground_Job_Kind is (Model.Foreground_Kind);

   function Foreground_Job_Is_Active (Model : Window_Model) return Boolean is
     (Model.Foreground_Kind /= No_Foreground_Job);

   procedure End_Foreground_Job (Model : in out Window_Model) renames Support.End_Foreground_Job;

   function Foreground_Progress_Of (Model : Window_Model) return Foreground_Progress is
     (case Model.Foreground_Kind is
         when No_Foreground_Job => (others => <>),
         when Paste_Job =>
           (Done      => Model.Paste_Exec.Done,
            Total     => Model.Paste_Exec.Total,
            Name      => Model.Paste_Exec.Current,
            Moving    => Files.File_System_Types."=" (Model.Paste_Exec.Mode, Files.File_System_Types.Drop_Move),
            Label_Key => Null_Unbounded_String,
            Paused    => Model.Foreground_Paused,
            Waiting   => Natural (Model.Waiting_Pastes.Length),
            Copied         => Model.Paste_Exec.Copied_Before + Model.Paste_Exec.Copied_Now,
            --  What grew since it was measured counts too.
            Bytes_Total    =>
              (if Model.Paste_Exec.Bytes_Total = 0 then 0
               else Long_Long_Integer'Max
                      (Model.Paste_Exec.Bytes_Total, Model.Paste_Exec.Copied_Before + Model.Paste_Exec.Copied_Now)),
            Bytes_A_Second => Model.Paste_Exec.Bytes_A_Second),
         when Operation_Job =>
           (Done      => 0,
            Total     => 1,
            Name      => Model.Operation_Name,
            Moving    => False,
            Label_Key => Model.Operation_Label_Key,
            Paused    => Model.Foreground_Paused,
            Waiting   => Natural (Model.Waiting_Pastes.Length),
            others    => <>));

   procedure Set_Paused (Model : in out Window_Model; Paused : Boolean) is
   begin
      if Model.Foreground_Kind /= No_Foreground_Job and then Model.Foreground_Paused /= Paused then
         Support.Touch_Header (Model);
         Model.Foreground_Paused := Paused;
      end if;
   end Set_Paused;

   function Is_Paused (Model : Window_Model) return Boolean is (Model.Foreground_Paused);

   procedure Begin_Operation_Job
     (Model : in out Window_Model; Job : Files.Jobs.Process.Session; Label_Key : String) is
   begin
      End_Foreground_Job (Model);
      Support.Claim_Overlay_Input (Model);
      Model.Foreground_Kind := Operation_Job;
      Model.Operation_Job := Job;
      Model.Operation_Label_Key := To_Unbounded_String (Label_Key);
      Model.Operation_Name := To_Unbounded_String (Current_Path (Model));
      Support.Touch_Header (Model);
   end Begin_Operation_Job;

   function Background_Operation (Model : Window_Model) return Files.Jobs.Process.Session is (Model.Operation_Job);

   procedure Defer_Operation_Merge (Model : in out Window_Model; Deadline : Ada.Real_Time.Time) is
   begin
      Model.Operation_Merge_Deferred := True;
      Model.Operation_Merge_Deadline := Deadline;
   end Defer_Operation_Merge;

   function Operation_Merge_Deferred (Model : Window_Model) return Boolean is (Model.Operation_Merge_Deferred);

   function Operation_Merge_Deadline (Model : Window_Model) return Ada.Real_Time.Time is
     (Model.Operation_Merge_Deadline);

   procedure Set_Background_Refresh (Model : in out Window_Model; Job : Files.Jobs.Process.Session) is
   begin
      Model.Refresh_Job := Job;
      if Model.Search_Running then
         --  The search was the read replaced: its rows stay, what the bottom
         --  bar and an empty list say changes.
         Model.Search_Running := False;
         Support.Touch (Model);
      end if;
   end Set_Background_Refresh;

   function Background_Refresh (Model : Window_Model) return Files.Jobs.Process.Session is (Model.Refresh_Job);

end Files.Model.Jobs;
