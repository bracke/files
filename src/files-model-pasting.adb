with Files.Model.Support;
with Files.Undo.History;
with Files.Name_Parts;
with Files.Timing;

package body Files.Model.Pasting is

   use Ada.Strings.Unbounded;
   use Files.Model.Support;

   procedure Begin_Conflict
     (Model           : in out Window_Model;
      Items           : Files.Paste.Work_Item_Vectors.Vector;
      Existing        : Files.Types.String_Vectors.Vector;
      Mode            : Files.File_System_Types.Drop_Import_Mode;
      Index           : Positive;
      Clear_Clipboard : Boolean := True) is
   begin
      Touch_Header (Model);
      Claim_Overlay_Input (Model);
      Model.Paste_Conflict :=
        (Active           => True,
         Items            => Items,
         Existing         => Existing,
         Mode             => Mode,
         Clears_Clipboard => Clear_Clipboard,
         Index            => Index,
         others           => <>);
      for Ignore in Items.First_Index .. Items.Last_Index loop
         Model.Paste_Conflict.Overrides.Append (Files.Paste.Decision_Pending);
      end loop;
   end Begin_Conflict;

   function Conflict_Of (Model : Window_Model) return Files.Paste_States.Conflict_State is (Model.Paste_Conflict);

   function Conflict_Is_Active
     (Model : Window_Model)
      return Boolean is
     (Model.Paste_Conflict.Active);

   function Conflict_Name
     (Model : Window_Model)
      return String is
   begin
      if Model.Paste_Conflict.Active
        and then Model.Paste_Conflict.Index
                 in Model.Paste_Conflict.Items.First_Index
                    .. Model.Paste_Conflict.Items.Last_Index
      then
         return To_String
           (Model.Paste_Conflict.Items.Element
              (Model.Paste_Conflict.Index).Dest_Name);
      end if;
      return "";
   end Conflict_Name;

   function Conflict_Apply_All
     (Model : Window_Model)
      return Boolean is
     (Model.Paste_Conflict.Apply_All);

   procedure Toggle_Conflict_Apply_All
     (Model : in out Window_Model) is
   begin
      Touch_Header (Model);
      Model.Paste_Conflict.Apply_All := not Model.Paste_Conflict.Apply_All;
   end Toggle_Conflict_Apply_All;

   procedure Set_Conflict_Policy
     (Model  : in out Window_Model;
      Policy : Files.Paste.Conflict_Policy) is
   begin
      Touch_Header (Model);
      Model.Paste_Conflict.Policy := Policy;
   end Set_Conflict_Policy;

   procedure Set_Conflict_Override
     (Model    : in out Window_Model;
      Index    : Positive;
      Decision : Files.Paste.Item_Decision) is
   begin
      Touch_Header (Model);
      if Index <= Natural (Model.Paste_Conflict.Overrides.Length) then
         Model.Paste_Conflict.Overrides.Replace_Element (Index, Decision);
      end if;
   end Set_Conflict_Override;

   procedure Set_Conflict_Index
     (Model : in out Window_Model;
      Index : Positive) is
   begin
      Touch_Header (Model);
      Model.Paste_Conflict.Index := Index;
   end Set_Conflict_Index;

   procedure Clear_Conflict
     (Model : in out Window_Model) is
   begin
      Touch_Header (Model);
      Model.Paste_Conflict := (others => <>);
   end Clear_Conflict;

   procedure Begin_Execution
     (Model           : in out Window_Model;
      Actions         : Files.Paste.Resolved_Action_Vectors.Vector;
      Mode            : Files.File_System_Types.Drop_Import_Mode;
      Clear_Clipboard : Boolean := True;
      Batch           : Files.Jobs.Copy_Context.Session := Files.Jobs.Copy_Context.Empty_Session)
   is
      Writes : Natural := 0;
   begin
      --  The previous helpers' handles are released (End_Foreground_Job).
      Support.End_Foreground_Job (Model);
      --  A read in flight was owed and released by the caller
      --  (Files.Refresh.Owe_In_Flight).
      Model.Refresh_Job := Released_Process;
      Model.Foreground_Kind := Paste_Job;
      --  The progress dialog is the header's; no row changes until the
      --  paste's own reload.
      Touch_Header (Model);
      Claim_Overlay_Input (Model);
      for Action of Actions loop
         if not Action.Skip then
            Writes := Writes + 1;
         end if;
      end loop;

      Model.Paste_Exec :=
        (Active           => True,
         Actions          => Actions,
         Total            => Writes,
         Copy_Context     => Batch,
         Mode             => Mode,
         Clears_Clipboard => Clear_Clipboard,
         others           => <>);
   end Begin_Execution;

   function Execution_Of (Model : Window_Model) return Files.Paste_States.Execution_State is (Model.Paste_Exec);

   function Job (Model : Window_Model) return Files.Jobs.Process.Session is (Model.Paste_Exec_Job);

   procedure Set_Job (Model : in out Window_Model; Job : Files.Jobs.Process.Session) is
   begin
      Model.Paste_Exec_Job := Job;
   end Set_Job;

   procedure Note_Action_Started (Model : in out Window_Model) is
   begin
      Model.Paste_Exec.Current :=
        To_Unbounded_String
          (Files.Name_Parts.Leaf_Of
             (To_String (Model.Paste_Exec.Actions.Element (Model.Paste_Exec.Cursor + 1).Source_Path)));
      Support.Touch_Header (Model);
   end Note_Action_Started;

   Read_Interval : constant Ada.Real_Time.Time_Span := Ada.Real_Time.Milliseconds (250);

   --  Over how long a speed is measured.
   Rate_Interval : constant Ada.Real_Time.Time_Span := Ada.Real_Time.Seconds (1);

   function Copied_Is_Due (Model : Window_Model; Now : Ada.Real_Time.Time) return Boolean is
     (Model.Paste_Exec.Active and then Files.Timing.Elapsed (Now, Model.Paste_Exec.Read_At, Read_Interval));

   procedure Note_Copied
     (Model : in out Window_Model;
      Bytes : Long_Long_Integer;
      Now   : Ada.Real_Time.Time;
      Ended : Boolean := False)
   is
      use type Ada.Real_Time.Time;
      Exec   : Files.Paste_States.Execution_State renames Model.Paste_Exec;
      Copied : constant Long_Long_Integer := Exec.Copied_Before + Bytes;
   begin
      Exec.Read_At := Now;
      if Bytes /= Exec.Copied_Now then
         Support.Touch_Header (Model);
         Exec.Copied_Now := Bytes;
      end if;
      if Model.Foreground_Paused or else Exec.Rate_Since = Ada.Real_Time.Time_First then
         Exec.Rate_Since := Now;
         Exec.Rate_Bytes := Copied;
      elsif Files.Timing.Elapsed (Now, Exec.Rate_Since, Rate_Interval) then
         declare
            Measured : constant Long_Long_Integer :=
              Long_Long_Integer
                (Long_Long_Float (Long_Long_Integer'Max (0, Copied - Exec.Rate_Bytes))
                 / Long_Long_Float (Files.Timing.Time_Since (Now, Exec.Rate_Since)));
         begin
            --  Evened out, so that the time left does not jump about.
            Exec.Bytes_A_Second :=
              (if Exec.Bytes_A_Second = 0 then Measured
               else Exec.Bytes_A_Second / 3 * 2 + Measured / 3);
         end;
         Exec.Rate_Since := Now;
         Exec.Rate_Bytes := Copied;
         Support.Touch_Header (Model);
      end if;
      if Ended then
         Exec.Copied_Before := Copied;
         Exec.Copied_Now := 0;
      end if;
   end Note_Copied;

   function Wants_Bytes_Total (Model : Window_Model) return Boolean is
     (Model.Paste_Exec.Active
      and then not Model.Paste_Exec.Cancelled
      and then not Model.Paste_Exec.Bytes_Measured
      and then Model.Background_Transfers_Value
      and then (Files.File_System_Types."=" (Model.Paste_Exec.Mode, Files.File_System_Types.Drop_Copy)
                or else Model.Paste_Exec.Copied_Before + Model.Paste_Exec.Copied_Now > 0));

   function Sources (Model : Window_Model) return Files.Types.String_Vectors.Vector is
   begin
      return Paths : Files.Types.String_Vectors.Vector do
         for Action of Model.Paste_Exec.Actions loop
            if not Action.Skip then
               Paths.Append (Action.Source_Path);
            end if;
         end loop;
      end return;
   end Sources;

   procedure Set_Bytes_Total (Model : in out Window_Model; Bytes : Long_Long_Integer) is
   begin
      if Model.Paste_Exec.Active then
         Support.Touch_Header (Model);
         Model.Paste_Exec.Bytes_Measured := True;
         Model.Paste_Exec.Bytes_Total := Bytes;
      end if;
   end Set_Bytes_Total;

   function Execution_Is_Active
     (Model : Window_Model)
      return Boolean is
     (Model.Paste_Exec.Active);

   function Execution_Mode
     (Model : Window_Model)
      return Files.File_System_Types.Drop_Import_Mode is
     (Model.Paste_Exec.Mode);

   function Execution_Cancelled
     (Model : Window_Model)
      return Boolean is
     (Model.Paste_Exec.Cancelled);

   function Execution_Cursor
     (Model : Window_Model)
      return Natural is
     (Model.Paste_Exec.Cursor);

   function Execution_Action_Count
     (Model : Window_Model)
      return Natural is
     (Natural (Model.Paste_Exec.Actions.Length));

   function Execution_Action
     (Model : Window_Model;
      Index : Positive)
      return Files.Paste.Resolved_Action is
     (Model.Paste_Exec.Actions.Element (Index));

   function Execution_Copy_Context (Model : Window_Model) return Files.Jobs.Copy_Context.Session is
     (Model.Paste_Exec.Copy_Context);

   procedure Record_Replaced_Trash
     (Model      : in out Window_Model;
      Trash_Path : Files.Types.UString;
      Identity : String;
      Original_Path : String;
      Verified : Boolean) is
   begin
      Touch_Header (Model);
      Model.Paste_Exec.Replaced.Append
        (Files.Undo.History.Recorded_Original'
           (Original   =>
              (Trash    => Trash_Path,
               Identity => To_Unbounded_String (Identity),
               Target   => To_Unbounded_String (Original_Path)),
            Provenance => (if Verified then Files.Undo.History.Verified else Files.Undo.History.Published)));
   end Record_Replaced_Trash;

   procedure Skip_Action
     (Model : in out Window_Model) is
   begin
      Touch_Header (Model);
      Model.Paste_Exec.Cursor := Model.Paste_Exec.Cursor + 1;
   end Skip_Action;

   procedure Record_Write
     (Model       : in out Window_Model;
      Dest_Path   : Files.Types.UString;
      Source_Path : Files.Types.UString;
      Name        : String;
      Identity    : String;
      Tree_Revision : String;
      Verified    : Boolean) is
   begin
      Touch_Header (Model);
      Model.Paste_Exec.Cursor := Model.Paste_Exec.Cursor + 1;
      Model.Paste_Exec.Done := Model.Paste_Exec.Done + 1;
      Model.Paste_Exec.Current := To_Unbounded_String (Name);
      if Length (Model.Paste_Exec.First_Dest) = 0 then
         Model.Paste_Exec.First_Dest := Dest_Path;
      end if;
      Model.Paste_Exec.Written.Append
        (Files.Undo.History.Recorded_Item'
           (Item       =>
              (From          => Dest_Path,
               To            => Source_Path,
               Identity      => To_Unbounded_String (Identity),
               Tree_Revision => To_Unbounded_String (Tree_Revision),
               others        => <>),
            Provenance => (if Verified then Files.Undo.History.Verified else Files.Undo.History.Published)));
   end Record_Write;

   procedure Set_Cancelled
     (Model     : in out Window_Model;
      Requested : Boolean) is
   begin
      Support.Touch_Header (Model);
      Model.Paste_Exec.Cancelled := Requested;
   end Set_Cancelled;

   procedure Add_Waiting (Model : in out Window_Model; Paste : Files.Paste_States.Waiting_Paste) is
   begin
      Support.Touch_Header (Model);
      Model.Waiting_Pastes.Append (Paste);
   end Add_Waiting;

   function Has_Waiting (Model : Window_Model) return Boolean is (not Model.Waiting_Pastes.Is_Empty);

   procedure Take_Waiting (Model : in out Window_Model; Paste : out Files.Paste_States.Waiting_Paste) is
   begin
      Support.Touch_Header (Model);
      Paste := Model.Waiting_Pastes.First_Element;
      Model.Waiting_Pastes.Delete_First;
   end Take_Waiting;

end Files.Model.Pasting;
