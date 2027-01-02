with Files.Model.Recent;
with Files.Model.Filtering;
with Files.Model.Jobs;
with Files.IO.Record_Fields;
with Files.Operations.Undo_Recording;
with Files.Jobs.Helper_Modes;
with Ada.Containers.Indefinite_Hashed_Maps;
with Ada.Strings.Hash;
with Files.Diagnostics;
with Ada.Directories;
with Ada.IO_Exceptions;
with Ada.Strings.Unbounded;

with Files.Jobs.Context;
with Files.Job_Payloads;
with Files.Jobs.Records;
with Files.IO.Lease_Streams;
with Files.Undo.Journal;
with Files.Refresh;
with Files.Jobs.Process;
with Files.Path_Checks;
with Files.Model.Pasting;
with Files.Model.History;
with Files.Model.Selection;
with Files.Undo.History;
with Ada.Real_Time;
with Files.Text_Basics;
with Files.Commands;

package body Files.Job_Drivers.Operation is
   use Ada.Strings.Unbounded;
   use type Files.Operation_Results.Operation_Status;
   use type Files.Undo.Journal.Read_Outcome;

   --  How long a finished helper whose journal could not be read is kept,
   --  its transport and all, its journal read once a poll, before its
   --  history is given up and the operation reported with Undo_Lost_Key.
   Merge_Grace : constant Duration := 2.0;

   --  What an operation whose helper's history could not be taken back
   --  reports beside its own outcome: what it did may not be undoable.
   Undo_Lost_Key : constant String := "error.operation.undo_unavailable";

   Request_Header : constant String := "files-operation-request-11";
   --  Version 2 dropped the operation result's copies of its action's
   --  executable, argument count and shell flag. The header changes with the
   --  layout so a helper from another build is refused, not misread.
   --  Version 3 carries the path moves as one list of (kind, from, to)
   --  records instead of two parallel path lists. Request version 4 adds
   --  the Sequence of the entry an Undo takes; a request carries the
   --  window's search scope and query too, which a helper searches again.
   --  Result version 4 adds the full path of the item to select (Selection_Path): search
   --  results may list two items of one name.
   Result_Header : constant String := "files-operation-result-7";

   package Index_Maps is new Ada.Containers.Indefinite_Hashed_Maps
     (Key_Type        => String,
      Element_Type    => Positive,
      Hash            => Ada.Strings.Hash,
      Equivalent_Keys => "=");

   --  The message for a job of Kind that failed without saying why.
   function Failure_Key (Kind : Operation_Kind) return String is
     (case Kind is
         when Duplicate                          => "error.duplicate.failed",
         when Compressing                        => "error.compress.failed",
         when Extract                            => "error.extract.failed",
         when Add_To_Archive                     => "error.add_archive.failed",
         when Trash                              => "error.trash.failed",
         when Delete_Permanently                 => "error.permanent_delete.failed",
         when Restore                            => "error.trash.restore_failed",
         when Empty_Trash                        => "error.trash.empty_failed",
         when Undo                               => "error.undo.failed",
         when Redo                               => "error.redo.failed",
         when Generate_Thumbnails                => "error.thumbnail.failed",
         when New_From_Template                  => "error.template.failed",
         when Rotate_Left | Rotate_Right         => "error.rotate.failed",
         when Change_Date                        => "error.date.failed",
         when Picture_Copies                     => "error.picture.failed",
         when Set_Tree_Permissions               => "error.permissions.failed",
         when Join_PDFs                          => "error.join.failed",
         when Take_Pages                         => "error.pages.failed",
         when Erase                              => "error.erase.failed",
         when Set_Sound_Detail                   => "error.tags.failed");

   function Request_Path_Is_Consistent
     (Root   : String;
      Recent : Boolean) return Boolean is
     ((if Recent then Root = "" else Files.Path_Checks.Valid_Absolute_Path (Root)));

   procedure Write_Request
     (Stream : not null access Ada.Streams.Root_Stream_Type'Class;
      Work : Request)
   is
   begin
      if not Request_Path_Is_Consistent
        (To_String (Work.Root), Work.Recent)
      then
         raise Ada.Directories.Use_Error;
      end if;
      String'Output (Stream, Request_Header);
      Operation_Kind'Output (Stream, Work.Kind);
      Files.IO.Record_Fields.Output_String
        (Stream, To_String (Work.Root), Files.Jobs.Records.Max_Path_Length);
      Boolean'Output (Stream, Work.Recent);
      Files.IO.Record_Fields.Output_String
        (Stream, To_String (Work.Home), Files.Jobs.Records.Max_Path_Length);
      Files.IO.Record_Fields.Output_String
        (Stream, To_String (Work.Query), Files.Jobs.Records.Max_Text_Length);
      Files.UI_Types.Search_Scope'Output (Stream, Work.Searched);
      Boolean'Output (Stream, Work.Leave_Results);
      Files.Job_Payloads.Write_Items (Stream, Work.Selected);
      Files.Job_Payloads.Write_Settings (Stream, Work.Settings);
      Natural'Output (Stream, Work.Context_Revision);
      Natural'Output (Stream, Work.View_Incarnation);
      Natural'Output (Stream, Work.Undo_Sequence);
      Boolean'Output (Stream, Work.Has_Password);
      Files.IO.Record_Fields.Output_String
        (Stream, To_String (Work.Entry_Name), Files.Jobs.Records.Max_Path_Length);
   end Write_Request;

   procedure Read_Request_Body
     (Stream : not null access Ada.Streams.Root_Stream_Type'Class;
      Work   : out Request) is
   begin
      Work.Kind := Operation_Kind'Input (Stream);
      Work.Root :=
        To_Unbounded_String (Files.IO.Record_Fields.Input_String (Stream, Files.Jobs.Records.Max_Path_Length));
      Work.Recent := Boolean'Input (Stream);
      Work.Home :=
        To_Unbounded_String (Files.IO.Record_Fields.Input_String (Stream, Files.Jobs.Records.Max_Path_Length));
      Work.Query :=
        To_Unbounded_String (Files.IO.Record_Fields.Input_String (Stream, Files.Jobs.Records.Max_Text_Length));
      Work.Searched := Files.UI_Types.Search_Scope'Input (Stream);
      Work.Leave_Results := Boolean'Input (Stream);
      Work.Selected := Files.Job_Payloads.Read_Items (Stream);
      Work.Settings := Files.Job_Payloads.Read_Settings (Stream);
      Work.Context_Revision := Natural'Input (Stream);
      Work.View_Incarnation := Natural'Input (Stream);
      Work.Undo_Sequence := Natural'Input (Stream);
      Work.Has_Password := Boolean'Input (Stream);
      Work.Entry_Name :=
        To_Unbounded_String (Files.IO.Record_Fields.Input_String (Stream, Files.Jobs.Records.Max_Path_Length));
   end Read_Request_Body;

   function Request_Is_Consistent (Work : Request) return Boolean is
     (Request_Path_Is_Consistent (To_String (Work.Root), Work.Recent));

   function Read_Request_Record is new Files.IO.Lease_Streams.Read_Record
     (Request, Read_Request_Body, Request_Is_Consistent);

   function Read_Request (Path : String) return Request is
     (Read_Request_Record (Path, Request_Header, Long_Long_Integer (Files.Jobs.Records.Max_Transport_Bytes)));

   procedure Write_Outcome
     (Stream : not null access Ada.Streams.Root_Stream_Type'Class;
      Done : Outcome)
   is
   begin
      String'Output (Stream, Result_Header);
      Operation_Kind'Output (Stream, Done.Kind);
      Boolean'Output (Stream, Done.Recent);
      Files.Job_Payloads.Write_Operation_Result (Stream, Done.Result);
      Files.Job_Payloads.Write_Items (Stream, Done.Items);
      Files.IO.Record_Fields.Output_String
        (Stream, To_String (Done.Selection), Files.Jobs.Records.Max_Path_Length);
      Files.IO.Record_Fields.Output_String
        (Stream, To_String (Done.Selection_Path), Files.Jobs.Records.Max_Path_Length);
      Files.UI_Types.Search_Scope'Output (Stream, Done.Searched);
      Files.IO.Record_Fields.Output_String
        (Stream, To_String (Done.Visible_Error),
         Files.Jobs.Records.Max_Error_Length);
      Files.IO.Record_Fields.Output_String
        (Stream, To_String (Done.Visible_Error_Path), Files.Jobs.Records.Max_Path_Length);
      Files.IO.Record_Fields.Output_String
        (Stream, To_String (Done.Visible_Notice), Files.Jobs.Records.Max_Error_Length);
      Files.Jobs.Records.Write_Signature (Stream, Done.Signature);
      Files.Jobs.Records.Write_Path_Moves (Stream, Done.Moves);
   end Write_Outcome;

   procedure Read_Outcome_Body
     (Stream : not null access Ada.Streams.Root_Stream_Type'Class;
      Done   : out Outcome) is
   begin
      Done.Kind := Operation_Kind'Input (Stream);
      Done.Recent := Boolean'Input (Stream);
      Done.Result := Files.Job_Payloads.Read_Operation_Result (Stream);
      Done.Items := Files.Job_Payloads.Read_Items (Stream);
      Done.Selection :=
        To_Unbounded_String (Files.IO.Record_Fields.Input_String (Stream, Files.Jobs.Records.Max_Path_Length));
      Done.Selection_Path :=
        To_Unbounded_String (Files.IO.Record_Fields.Input_String (Stream, Files.Jobs.Records.Max_Path_Length));
      Done.Searched := Files.UI_Types.Search_Scope'Input (Stream);
      Done.Visible_Error :=
        To_Unbounded_String (Files.IO.Record_Fields.Input_String (Stream, Files.Jobs.Records.Max_Error_Length));
      Done.Visible_Error_Path :=
        To_Unbounded_String (Files.IO.Record_Fields.Input_String (Stream, Files.Jobs.Records.Max_Path_Length));
      Done.Visible_Notice :=
        To_Unbounded_String (Files.IO.Record_Fields.Input_String (Stream, Files.Jobs.Records.Max_Error_Length));
      Done.Signature := Files.Jobs.Records.Read_Signature (Stream);
      Done.Moves := Files.Jobs.Records.Read_Path_Moves (Stream);
   end Read_Outcome_Body;

   --  Read_Path_Moves has checked every move against its kind already.
   function Outcome_Is_Consistent (Done : Outcome) return Boolean is
     (Natural (Done.Moves.Length) <= Files.Jobs.Records.Max_Path_Moves);

   function Read_Outcome_Record is new Files.IO.Lease_Streams.Read_Record
     (Outcome, Read_Outcome_Body, Outcome_Is_Consistent);

   function Read_Outcome (Path : String) return Outcome is
     (Read_Outcome_Record (Path, Result_Header, Long_Long_Integer (Files.Jobs.Records.Max_Transport_Bytes)));

   --  The command each operation runs for: its name is the progress label.
   function Command_Of (Kind : Operation_Kind) return Files.Commands.Command_Id is
     (case Kind is
         when Duplicate          => Files.Commands.Duplicate_Selected_Command,
         when Compress_Zip       => Files.Commands.Compress_Zip_Command,
         when Compress_Seven_Zip => Files.Commands.Compress_7z_Command,
         when Compress_Zstandard => Files.Commands.Compress_Zstandard_Command,
         when Compress_Gzip      => Files.Commands.Compress_Gzip_Command,
         when Compress_Xz        => Files.Commands.Compress_Xz_Command,
         when Compress_Protected => Files.Commands.Compress_Protected_Command,
         when Add_To_Archive     => Files.Commands.Add_To_Archive_Command,
         when Extract            => Files.Commands.Extract_Archive_Command,
         when Trash              => Files.Commands.Delete_Selected_Items_Command,
         when Delete_Permanently => Files.Commands.Delete_Selected_Permanently_Command,
         when Restore            => Files.Commands.Restore_From_Trash_Command,
         when Empty_Trash        => Files.Commands.Empty_Trash_Command,
         when Undo               => Files.Commands.Undo_Command,
         when Redo               => Files.Commands.Redo_Command,
         when Generate_Thumbnails => Files.Commands.Generate_Thumbnails_Command,
         when New_From_Template  => Files.Commands.New_From_Template_Command,
         when Rotate_Left        => Files.Commands.Rotate_Left_Command,
         when Rotate_Right       => Files.Commands.Rotate_Right_Command,
         when Change_Date        => Files.Commands.Change_Date_Command,
         when Resize_Pictures    => Files.Commands.Resize_Pictures_Command,
         when Convert_To_PNG     => Files.Commands.Convert_To_PNG_Command,
         when Convert_To_JPEG    => Files.Commands.Convert_To_JPEG_Command,
         when Compress_Encrypted => Files.Commands.Encrypt_Selected_Command,
         when Set_Tree_Permissions => Files.Commands.Set_Tree_Permissions_Command,
         when Crop_Pictures      => Files.Commands.Crop_Pictures_Command,
         when Remove_Picture_Details => Files.Commands.Remove_Picture_Details_Command,
         when Join_PDFs          => Files.Commands.Join_PDFs_Command,
         when Take_Pages         => Files.Commands.Take_Pages_Command,
         when Erase              => Files.Commands.Erase_Selected_Command,
         when Set_Sound_Detail   => Files.Commands.Edit_Sound_Details_Command);

   function Start
     (Model : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Kind : Operation_Kind;
      Archives : Files.Items.Item_Vectors.Vector := Files.Items.Item_Vectors.Empty_Vector;
      Password : String := "";
      Entry_Name : String := "") return Files.Operation_Results.Operation_Result
   is
      Job  : Files.Jobs.Process.Session;
      Work : Request :=
        (Kind => Kind, Root => To_Unbounded_String (Files.Model.Current_Path (Model)),
         Recent => Files.Model.Recent.In_Recent_View (Model),
         Home   => To_Unbounded_String (Files.Model.Home_Path (Model)),
         --  Run among search results, it searches again for the query they answer.
         Query => To_Unbounded_String (Files.Model.Filtering.Search_Query (Model)),
         Searched =>
           (if Files.Model.Filtering.Search_Results_Are_Active (Model)
            then Files.Model.Filtering.Search_Scope_Of (Model)
            else Files.UI_Types.Filter_Here),
         Leave_Results => False,
         Selected => (if Archives.Is_Empty then Files.Model.Selection.Selected_Items (Model) else Archives),
         Settings => Settings,
         Context_Revision => 0,
         View_Incarnation => Files.Model.View_Incarnation (Model),
         Undo_Sequence    =>
           (if Kind = Undo and then not Files.Model.History.Undo_Entries (Model).Is_Empty
            then Files.Model.History.Undo_Entries (Model).Last_Element.Sequence
            else 0),
         Has_Password     => Password /= "",
         Entry_Name       => To_Unbounded_String (Entry_Name));
   begin
      if Files.Model.Jobs.Foreground_Job_Is_Active (Model) or else Files.Model.Pasting.Conflict_Is_Active (Model) then
         return (Status => Files.Operation_Results.Operation_Disabled, others => <>);
      end if;
      if (Kind = Undo and then Files.Model.History.Undo_Entries (Model).Is_Empty)
        or else (Kind = Redo and then Files.Model.History.Redo_Entries (Model).Is_Empty)
      then
         Files.Model.Set_Error (Model, "error.undo.failed");
         return (Status => Files.Operation_Results.Operation_Failed,
                 Error_Key => To_Unbounded_String ("error.undo.failed"), others => <>);
      end if;
      if Kind not in Undo | Redo | Empty_Trash
        and then (Work.Selected.Is_Empty or else Files.Model.Selection.Includes_Temporary (Model))
      then
         declare
            --  Removing or restoring nothing is a selection problem; any other
            --  kind fails the way it fails without a reason of its own.
            Key : constant String :=
              (if Kind in Trash | Delete_Permanently | Erase | Restore then "error.selection.empty"
               else Failure_Key (Kind));
         begin
            Files.Model.Set_Error (Model, Key);
            return (Status    => Files.Operation_Results.Operation_Failed,
                    Error_Key => To_Unbounded_String (Key),
                    others    => <>);
         end;
      end if;
      --  Clearing an earlier diagnostic is itself listing-visible state. Capture
      --  the operation generation afterwards so ordinary startup does not make
      --  its own result stale, while later listing changes still do.
      Files.Refresh.Stop_Search (Model);
      Files.Model.Set_Error (Model, "");
      Work.Leave_Results :=
        Files.Model.Filtering.Search_Was_Stopped (Model)
        or else Files.Model.Filtering.Search_Was_Wide (Model)
        or else Files.UI_Types."=" (Work.Searched, Files.UI_Types.Search_Contents);
      Work.Context_Revision := Files.Model.Listing_Revision (Model);
      Files.Jobs.Process.Reserve (Job);
      Files.Undo.Journal.Save_To
        (Files.Jobs.Process.Path (Job, ""), Files.Model.History.State (Model),
         Mode => Files.Undo.Journal.Must_Commit);
      declare
         procedure Write (Stream : not null access Ada.Streams.Root_Stream_Type'Class) is
         begin
            Write_Request (Stream, Work);
         end Write;
      begin
         Files.Jobs.Process.Launch_With_Request (Job, Files.Jobs.Helper_Modes.Operation, Write'Access,
                                                 Secret => Password);
      end;
      Files.Refresh.Owe_In_Flight (Model);
      Files.Model.Jobs.Begin_Operation_Job
        (Model, Job,
         Files.Commands.Name_Key (Command_Of (Kind)));
      return (Status => Files.Operation_Results.Operation_Success, Path => Work.Root, others => <>);
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Job_Drivers.Operation");
         Files.Jobs.Process.Reset (Job);
         Files.Model.Set_Error (Model, Failure_Key (Kind));
         return (Status => Files.Operation_Results.Operation_Failed,
                 Error_Key => To_Unbounded_String (Failure_Key (Kind)), others => <>);
   end Start;

   --  A redo the helper did not finish: each entry it published joins the
   --  top redo entry's progress (its identity, tree revision and completion
   --  marker), so a retry skips it instead of meeting it as a collision.
   procedure Recover_Redo_Progress
     (Model   : in out Files.Model.Window_Model;
      Created : Files.Jobs.Context.Journal_Entry_Vectors.Vector)
   is
      Undo_Stack : constant Files.Undo.History.Undo_Entry_Vectors.Vector := Files.Model.History.Undo_Entries (Model);
      Redo_Stack : Files.Undo.History.Undo_Entry_Vectors.Vector := Files.Model.History.Redo_Entries (Model);
   begin
      if Redo_Stack.Is_Empty then
         return;
      end if;
      declare
         Action : Files.Undo.History.Undo_Entry := Redo_Stack.Last_Element;
         --  Each destination's place in the entry, and what is completed:
         --  looked up per created entry, not scanned for.
         Places    : Index_Maps.Map;
         Completed : Files.Types.String_Sets.Set;
      begin
         for Index in Action.Items.First_Index .. Action.Items.Last_Index loop
            if not Places.Contains (To_String (Action.Items (Index).From)) then
               Places.Insert (To_String (Action.Items (Index).From), Index);
            end if;
         end loop;
         for Path of Action.Forward_Completed loop
            Completed.Include (To_String (Path));
         end loop;
         for Published of Created loop
            declare
               Dest : constant String := To_String (Published.Destination);
            begin
               if Places.Contains (Dest) and then not Completed.Contains (Dest) then
                  Action.Items (Places.Element (Dest)).Identity := Published.Identity;
                  Action.Items (Places.Element (Dest)).Tree_Revision := Published.Tree_Revision;
                  Action.Forward_Completed.Append (Published.Destination);
                  Completed.Include (Dest);
               end if;
            end;
         end loop;
         Redo_Stack.Replace_Element (Redo_Stack.Last_Index, Action);
         Files.Model.History.Restore (Model, Undo_Stack, Redo_Stack);
      end;
   end Recover_Redo_Progress;

   --  What a creating helper published that no undo entry records becomes
   --  one undo-only entry, verified as published, so it can still be undone.
   procedure Record_Untracked_Creations
     (Model   : in out Files.Model.Window_Model;
      Created : Files.Jobs.Context.Journal_Entry_Vectors.Vector)
   is
      Untracked : Files.Undo.History.Undo_Item_Vectors.Vector;
      --  Every path the undo history already records as created.
      Recorded : Files.Types.String_Sets.Set;
   begin
      for Action of Files.Model.History.Undo_Entries (Model) loop
         for Item of Action.Items loop
            Recorded.Include (To_String (Item.From));
         end loop;
      end loop;
      for Published of Created loop
         if not Recorded.Contains (To_String (Published.Destination)) then
            Untracked.Append
              (Files.Undo.History.Undo_Item'
                 (From          => Published.Destination,
                  Identity      => Published.Identity,
                  Tree_Revision => Published.Tree_Revision,
                  others        => <>));
         end if;
      end loop;
      if not Untracked.Is_Empty then
         declare
            use type Files.Operations.Undo_Recording.Undo_Outcome;
            --  The helper's own failure is what the window says; a missing
            --  Undo for what it left is reported.
            Undo : constant Files.Operations.Undo_Recording.Undo_Outcome :=
              Files.Operations.Undo_Recording.Record_Undo
                (Model, Files.Undo.History.Undo_Delete_Created,
                 Files.Operations.Undo_Recording.Verified (Untracked),
                 Redoable => False);
         begin
            if Undo = Files.Operations.Undo_Recording.Undo_Unavailable then
               Files.Diagnostics.Trace ("Files.Job_Drivers.Operation", "untracked_creations_undo_unavailable");
            end if;
         end;
      end if;
   end Record_Untracked_Creations;

   --  A finished helper's journal merged into the window's history: read
   --  once, without waiting. One there but not readable this moment
   --  (another process holding it, a transient refusal) answers Unreadable,
   --  and Advance keeps the job and reads it again on a later poll
   --  (Defer_Merge). None at all is not waited for.
   function Merge_Journal
     (Directory : String;
      Model     : in out Files.Model.Window_Model)
      return Files.Undo.Journal.Read_Outcome
   is
      Journal : Files.Undo.Journal.Journal_Contents;
      Outcome : constant Files.Undo.Journal.Read_Outcome := Files.Undo.Journal.Read (Directory, Journal);
   begin
      if Outcome = Files.Undo.Journal.Read_Whole then
         Files.Model.History.Merge (Model, Journal.Undo, Journal.Redo, Journal.State);
      end if;
      return Outcome;
   end Merge_Journal;

   --  Leave the merge of the modal job's unreadable journal to a later
   --  poll, unless Merge_Grace has passed since its first refusal. The wait
   --  is the window's (Files.Model.Jobs.Defer_Operation_Merge), so it ends with
   --  the job however the job ends.
   --  @return True when it is left to a later poll.
   function Defer_Merge (Model : in out Files.Model.Window_Model; Directory : String) return Boolean is
      use type Ada.Real_Time.Time;
      Now : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
   begin
      if not Files.Model.Jobs.Operation_Merge_Deferred (Model) then
         Files.Model.Jobs.Defer_Operation_Merge (Model, Now + Ada.Real_Time.To_Time_Span (Merge_Grace));
         return True;
      elsif Now < Files.Model.Jobs.Operation_Merge_Deadline (Model) then
         return True;
      end if;
      Files.Diagnostics.Trace ("Files.Job_Drivers.Operation", "history_journal_given_up=" & Directory);
      return False;
   end Defer_Merge;

   --  A helper that ended without success, or whose journal could not be
   --  read, may still have published entries: read from its own journal of
   --  what it created, they join the history. An Undo whose journal was
   --  lost though it succeeded (Undone) did the step its request named:
   --  that entry leaves the undo stack, so Undo is not offered for it again,
   --  and Redo is not offered: what the helper would have recorded for it is
   --  lost, and the older steps the redo stack held are retired with it.
   procedure Recover_Undo
     (Model  : in out Files.Model.Window_Model;
      Job    : Files.Jobs.Process.Session;
      Undone : Boolean := False)
   is
      Work : constant Request := Read_Request (Files.Jobs.Process.Path (Job, Files.Jobs.Process.Request_File));
   begin
      if Work.Kind = Redo then
         Recover_Redo_Progress (Model, Files.Jobs.Context.Read_Created (Files.Jobs.Process.Path (Job, "")));
      elsif Work.Kind in Duplicate | Compressing | Extract
                           | New_From_Template | Picture_Copies | Join_PDFs | Take_Pages
      then
         Record_Untracked_Creations (Model, Files.Jobs.Context.Read_Created (Files.Jobs.Process.Path (Job, "")));
      elsif Work.Kind = Undo and then Undone then
         if Files.Model.History.Drop_Undone (Model, Work.Undo_Sequence) then
            Files.Operations.Undo_Recording.Settle_History (Model);
         else
            Files.Diagnostics.Trace
              ("Files.Job_Drivers.Operation",
               "undone_entry_not_newest=" & Files.Text_Basics.Natural_Text (Work.Undo_Sequence));
         end if;
      end if;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Job_Drivers.Operation");
   end Recover_Undo;

   --  What a finished operation does to the window's view:
   --    * Reload_View: a destructive operation, or a creating one (or a
   --      thumbnail generation) that failed or was cancelled, has the view it
   --      started from read again, showing what it did make.
   --    * Apply_Snapshot: its listing, of the view as it still is, replaces
   --      the items.
   --    * Owe_Reload: same view, but a later listing change, or results the
   --      helper was told to leave to the window: read again once its
   --      diagnostic is final.
   --    * Report: same view, nothing to show but its diagnostic.
   --    * Leave_View: another view is shown now; its result is returned and
   --      the view left be.
   type Disposition is (Reload_View, Apply_Snapshot, Owe_Reload, Report, Leave_View);

   function Advance
     (Model : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model) return Files.Operation_Results.Operation_Result
   is separate;
end Files.Job_Drivers.Operation;
