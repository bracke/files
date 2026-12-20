with Files.File_System;
with Files.Diagnostics;
with Files.Jobs.Helper_Modes;
with Ada.Directories;
with Ada.Containers.Hashed_Maps;
with Ada.Streams;
with Ada.Strings.Unbounded.Hash;
with Files.IO.Record_Fields;
with Files.Jobs.Context;
with Files.Jobs.Records;
with Files.IO.Lease_Streams;
with Files.IO.Fs_Primitives;
with Hostkit.Fs;
with Files.Path_Checks;
with Files.Text_Basics;

package body Files.Folder_Size.Measuring is
   use Ada.Strings.Unbounded;

   Max_Request_Path_Length : constant := Files.IO.Record_Fields.Max_Path_Length;
   Max_Record_Bytes : constant := 64 * 1024;
   --  A batch request: up to Max_Batch paths, within this many bytes.
   Max_Request_Bytes : constant := 1024 * 1024;
   Request_Header : constant String := "files-folder-size-request-2";
   Result_Header : constant String := "files-folder-size-result-1";

   function Request_Path_Is_Valid (Path : String) return Boolean is
     (Files.Path_Checks.Valid_Absolute_Path (Path, Max_Request_Path_Length));

   function Request_Is_Consistent (Paths : Files.Types.String_Vectors.Vector) return Boolean is
     (for all Path of Paths => Request_Path_Is_Valid (To_String (Path)));

   procedure Write_Request
     (Stream : not null access Ada.Streams.Root_Stream_Type'Class;
      Paths  : Files.Types.String_Vectors.Vector)
   is
   begin
      if Paths.Is_Empty or else Natural (Paths.Length) > Max_Batch then
         raise Ada.Directories.Use_Error;
      end if;
      if not Request_Is_Consistent (Paths) then
         raise Ada.Directories.Use_Error;
      end if;
      String'Output (Stream, Request_Header);
      Files.IO.Record_Fields.Output_Strings (Stream, Paths, Max_Batch, Max_Request_Path_Length);
   end Write_Request;

   procedure Read_Request_Body
     (Stream : not null access Ada.Streams.Root_Stream_Type'Class;
      Paths  : out Files.Types.String_Vectors.Vector) is
   begin
      Paths := Files.IO.Record_Fields.Input_Strings
        (Stream, Max_Count => Max_Batch, Max_Length => Max_Request_Path_Length, Min_Count => 1);
   end Read_Request_Body;

   function Read_Request_Record is new Files.IO.Lease_Streams.Read_Record
     (Files.Types.String_Vectors.Vector, Read_Request_Body, Request_Is_Consistent);

   function Read_Request (Path : String) return Files.Types.String_Vectors.Vector is
     (Read_Request_Record (Path, Request_Header, Long_Long_Integer (Max_Request_Bytes)));

   --  The helper publishes the Index-th result under this name once written.
   function Result_Name (Index : Positive) return String is
     ("result-" & Files.Text_Basics.Natural_Text (Index));

   --  The helper publishes, and replaces, the totals so far of the Index-th
   --  directory under this name while it measures it.
   function Progress_Name (Index : Positive) return String is
     ("progress-" & Files.Text_Basics.Natural_Text (Index));

   --  What Write_Result refuses to write.
   function Result_Is_Consistent (Result : Files.File_System_Types.Directory_Size_Result) return Boolean is
     (Result.Total_Bytes >= 0
      and then Result.File_Count <= Result.Item_Count
      and then
        (Result.Available
         or else
           (Result.Total_Bytes = 0
            and then Result.File_Count = 0
            and then Result.Item_Count = 0
            and then not Result.Capped)));

   procedure Write_Result
     (Stream : not null access Ada.Streams.Root_Stream_Type'Class;
      Result : Files.File_System_Types.Directory_Size_Result)
   is
   begin
      if not Result_Is_Consistent (Result) then
         raise Ada.Directories.Use_Error;
      end if;
      String'Output (Stream, Result_Header);
      Boolean'Output (Stream, Result.Available);
      Long_Long_Integer'Output (Stream, Result.Total_Bytes);
      Natural'Output (Stream, Result.File_Count);
      Natural'Output (Stream, Result.Item_Count);
      Boolean'Output (Stream, Result.Capped);
   end Write_Result;

   procedure Read_Result_Body
     (Stream : not null access Ada.Streams.Root_Stream_Type'Class;
      Result : out Files.File_System_Types.Directory_Size_Result) is
   begin
      Result.Available := Boolean'Input (Stream);
      Result.Total_Bytes := Long_Long_Integer'Input (Stream);
      Result.File_Count := Natural'Input (Stream);
      Result.Item_Count := Natural'Input (Stream);
      Result.Capped := Boolean'Input (Stream);
   end Read_Result_Body;

   function Read_Result_Record is new Files.IO.Lease_Streams.Read_Record
     (Files.File_System_Types.Directory_Size_Result, Read_Result_Body, Result_Is_Consistent);

   function Read_Result
     (Path : String)
      return Files.File_System_Types.Directory_Size_Result is
     (Read_Result_Record (Path, Result_Header, Long_Long_Integer (Max_Record_Bytes)));

   --  Whether a finished measurement of Path, asked for as listed at Listed,
   --  waits to be handed over: one of an older listing does not count.
   function Is_Queued (Scan : Session; Path : Unbounded_String; Listed : Ada.Calendar.Time) return Boolean is
     (for some Done of Scan.Done_Queue => Done.Path = Path and then Ada.Calendar."=" (Done.Listed, Listed));

   --  The batch's Index-th directory answered: Result, as asked for.
   function Answer
     (Scan   : Session;
      Index  : Positive;
      Result : Files.File_System_Types.Directory_Size_Result) return Measurement is
     ((Path => Scan.Batch (Index).Path, Result => Result, Listed => Scan.Batch (Index).Listed));

   procedure Start_Next (Scan : in out Session) is
      Bytes : Natural := 0;
      Paths : Files.Types.String_Vectors.Vector;

      procedure Write (Stream : not null access Ada.Streams.Root_Stream_Type'Class) is
      begin
         Write_Request (Stream, Paths);
      end Write;
   begin
      Scan.Batch.Clear;
      Scan.Next_Result := 1;
      Scan.Read_Retries := 0;
      Scan.Progress := (others => <>);
      Scan.Progress_Fresh := False;
      --  As many as fit one request.
      while not Scan.Targets.Is_Empty
        and then Natural (Scan.Batch.Length) < Max_Batch
        and then Bytes + Length (Scan.Targets.First_Element.Path) + 64 <= Max_Request_Bytes
      loop
         Bytes := Bytes + Length (Scan.Targets.First_Element.Path) + 64;
         Scan.Batch.Append (Scan.Targets.First_Element);
         Paths.Append (Scan.Targets.First_Element.Path);
         Scan.Targets.Delete_First;
      end loop;
      if Scan.Batch.Is_Empty then
         return;
      end if;
      Files.Jobs.Process.Reserve (Scan.Job);
      Files.Jobs.Process.Launch_With_Request (Scan.Job, Files.Jobs.Helper_Modes.Folder_Size, Write'Access);
      Test_Helper_Starts := (if Test_Helper_Starts = Natural'Last then 0 else Test_Helper_Starts + 1);
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Folder_Size");
         Files.Jobs.Process.Reset (Scan.Job);
         --  Every directory of the batch is answered, unmeasured.
         for Index in 1 .. Natural (Scan.Batch.Length) loop
            Scan.Done_Queue.Append (Answer (Scan, Index, (others => <>)));
         end loop;
         Scan.Batch.Clear;
   end Start_Next;

   procedure Set_Targets (Scan : in out Session; Targets : Target_Vectors.Vector) is
      package Time_Maps is new Ada.Containers.Hashed_Maps
        (Key_Type        => Unbounded_String,
         Element_Type    => Ada.Calendar.Time,
         Hash            => Ada.Strings.Unbounded.Hash,
         Equivalent_Keys => Ada.Strings.Unbounded."=",
         "="             => Ada.Calendar."=");
      --  Each wanted directory, and when it was listed.
      Requested : Time_Maps.Map;
      Keep      : Boolean;
   begin
      for Wanted of Targets loop
         if Request_Path_Is_Valid (To_String (Wanted.Path)) then
            Requested.Include (Wanted.Path, Wanted.Listed);
         end if;
      end loop;
      --  The running helper is kept while it has directories left to report
      --  and every one of them is still wanted, as listed when it was asked
      --  for; those are not asked again.
      Keep := Files.Jobs.Process.Active (Scan.Job)
        and then Scan.Next_Result <= Natural (Scan.Batch.Length)
        and then (for all Index in Scan.Next_Result .. Natural (Scan.Batch.Length) =>
                    Requested.Contains (Scan.Batch (Index).Path)
                    and then Ada.Calendar."="
                      (Requested.Element (Scan.Batch (Index).Path), Scan.Batch (Index).Listed));
      if Keep then
         for Index in Scan.Next_Result .. Natural (Scan.Batch.Length) loop
            Requested.Exclude (Scan.Batch (Index).Path);
         end loop;
      end if;
      Scan.Targets.Clear;
      for Wanted of Targets loop
         if Requested.Contains (Wanted.Path)
           and then not Is_Queued (Scan, Wanted.Path, Requested.Element (Wanted.Path))
         then
            Scan.Targets.Append (Target'(Path => Wanted.Path, Listed => Requested.Element (Wanted.Path)));
            Requested.Delete (Wanted.Path);
         end if;
      end loop;
      if not Keep then
         Files.Jobs.Process.Reset (Scan.Job);
         Start_Next (Scan);
      end if;
   end Set_Targets;

   procedure Set_Targets (Scan : in out Session; Paths : Files.Types.String_Vectors.Vector) is
      Targets : Target_Vectors.Vector;
   begin
      for Path of Paths loop
         Targets.Append (Target'(Path => Path, Listed => Files.Types.Unknown_Time));
      end loop;
      Set_Targets (Scan, Targets);
   end Set_Targets;

   procedure Measure_Again (Scan : in out Session; Path : String; Listed : Ada.Calendar.Time) is
      Item : constant Unbounded_String := To_Unbounded_String (Path);
   begin
      if not Request_Path_Is_Valid (Path)
        or else Is_Queued (Scan, Item, Listed)
        or else (for some Wanted of Scan.Targets => Wanted.Path = Item)
        or else (for some Index in Scan.Next_Result .. Natural (Scan.Batch.Length) =>
                   Scan.Batch (Index).Path = Item
                   and then Ada.Calendar."=" (Scan.Batch (Index).Listed, Listed))
      then
         return;
      end if;
      --  Behind the targets: Step starts it once the running helper stops.
      Scan.Targets.Append (Target'(Path => Item, Listed => Listed));
   end Measure_Again;

   procedure Cancel (Scan : in out Session) is
   begin
      Scan.Set_For_Rows := Natural'Last;
      Scan.Set_For_Selection := Natural'Last;
      Files.Jobs.Process.Reset (Scan.Job);
      Scan.Targets.Clear;
      Scan.Batch.Clear;
      Scan.Next_Result := 1;
      Scan.Read_Retries := 0;
      Scan.Progress := (others => <>);
      Scan.Progress_Fresh := False;
   end Cancel;

   procedure Abandon (Scan : in out Session) is
   begin
      Cancel (Scan);
      Scan.Done_Queue.Clear;
   end Abandon;

   --  Look, a few times a second, for the totals so far of the directory the
   --  helper is measuring. Whatever goes wrong (not there yet, being
   --  replaced as it is read) leaves the last ones standing: the next look
   --  comes soon, and the measurement itself does not depend on these.
   procedure Read_Progress (Scan : in out Session) is
      use type Ada.Real_Time.Time;
      Now    : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
      Name   : constant String := Files.Jobs.Process.Path (Scan.Job, Progress_Name (Scan.Next_Result));
      So_Far : Files.File_System_Types.Directory_Size_Result;
   begin
      if Now < Scan.Progress_Read_At + Progress_Interval then
         return;
      end if;
      Scan.Progress_Read_At := Now;
      --  refusal-safe: totals not seen are simply not shown yet.
      if not Files.IO.Fs_Primitives.Exists (Name) then
         return;
      end if;
      So_Far := Read_Result (Name);
      if So_Far.Available
        and then (So_Far.Total_Bytes /= Scan.Progress.Total_Bytes
                  or else So_Far.Item_Count /= Scan.Progress.Item_Count)
      then
         Scan.Progress := So_Far;
         Scan.Progress_Fresh := True;
      end if;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Folder_Size");
   end Read_Progress;

   procedure Take_Progress
     (Scan   : in out Session;
      Path   : out Unbounded_String;
      So_Far : out Files.File_System_Types.Directory_Size_Result;
      Fresh  : out Boolean) is
   begin
      Fresh := Scan.Progress_Fresh and then Scan.Next_Result <= Natural (Scan.Batch.Length);
      Scan.Progress_Fresh := False;
      if Fresh then
         Path := Scan.Batch (Scan.Next_Result).Path;
         So_Far := Scan.Progress;
      else
         Path := Null_Unbounded_String;
         So_Far := (others => <>);
      end if;
   end Take_Progress;

   --  Take the helper's published results, in order. A result that is there
   --  but will not open yet (on Windows, a file just renamed into place can
   --  refuse its lease for a moment: CI saw this answer a folder as
   --  unmeasured) is read again on a later step: while the helper runs, for
   --  as long as it takes; once it has Finished, on Finished_Read_Retries
   --  more steps, and then it is answered unmeasured. Nothing here waits.
   --
   --  @param Waiting Set True when a finished helper's result is to be read
   --    again on a later step.
   procedure Collect (Scan : in out Session; Finished : Boolean; Waiting : out Boolean) is
   begin
      Waiting := False;
      while Scan.Next_Result <= Natural (Scan.Batch.Length) loop
         declare
            Name : constant String :=
              Files.Jobs.Process.Path (Scan.Job, Result_Name (Scan.Next_Result));
            Result : Files.File_System_Types.Directory_Size_Result;
            Read   : Boolean := False;
         begin
            --  refusal-safe: a result not seen is waited for; once the helper
            --  ends, the directories it never answered are unmeasured.
            if not Files.IO.Fs_Primitives.Exists (Name) then
               if not Finished then
                  Read_Progress (Scan);
               end if;
               exit;
            end if;
            begin
               if Test_Unreadable_Results > 0 then
                  Test_Unreadable_Results := Test_Unreadable_Results - 1;
                  raise Ada.Directories.Use_Error;
               end if;
               Result := Read_Result (Name);
               Read := True;
            exception
               when Swallowed : others =>
                  Files.Diagnostics.Note (Swallowed, "Files.Folder_Size");
            end;
            if not Read then
               exit when not Finished;
               if Scan.Read_Retries < Finished_Read_Retries then
                  Scan.Read_Retries := Scan.Read_Retries + 1;
                  Waiting := True;
                  exit;
               end if;
               Result := (others => <>);
            end if;
            Scan.Read_Retries := 0;
            Scan.Done_Queue.Append (Answer (Scan, Scan.Next_Result, Result));
            Scan.Next_Result := Scan.Next_Result + 1;
            --  The next directory's totals start over.
            Scan.Progress := (others => <>);
            Scan.Progress_Fresh := False;
         end;
      end loop;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Folder_Size");
   end Collect;

   procedure Step (Scan : in out Session) is
      Finished, Waiting : Boolean;
      --  Poll's cancelled state, which a scan has no use for (below).
      Discarded_Cancelled : Boolean;
   begin
      if not Files.Jobs.Process.Active (Scan.Job) then
         --  A batch whose helper could not start was answered unmeasured;
         --  the directories after it still wait for one. A launch that keeps
         --  failing answers a batch per step, so they all get an answer.
         if not Scan.Targets.Is_Empty then
            Start_Next (Scan);
         end if;
         return;
      end if;
      --  A scan is stopped by Reset (Cancel), never by Jobs.Process.Cancel, so
      --  the cancelled state carries nothing here: a finished helper is
      --  collected and the next batch started either way.
      Files.Jobs.Process.Poll (Scan.Job, Finished, Discarded_Cancelled);
      Collect (Scan, Finished, Waiting);
      if not Finished or else Waiting then
         return;
      end if;
      --  What a helper that stopped early did not measure is answered,
      --  unmeasured, so the window does not wait for it.
      for Index in Scan.Next_Result .. Natural (Scan.Batch.Length) loop
         Scan.Done_Queue.Append (Answer (Scan, Index, (others => <>)));
      end loop;
      Files.Jobs.Process.Reset (Scan.Job);
      Start_Next (Scan);
   end Step;

   procedure Take_All (Scan : in out Session; Taken : out Measurement_Vectors.Vector) is
   begin
      Taken.Move (Scan.Done_Queue);
   end Take_All;

   procedure Take_Due
     (Scan  : in out Session;
      Now   : Ada.Real_Time.Time;
      Taken : out Measurement_Vectors.Vector)
   is
      use type Ada.Real_Time.Time;
      Working : constant Boolean := Files.Jobs.Process.Active (Scan.Job) or else not Scan.Targets.Is_Empty;
   begin
      Taken.Clear;
      if Scan.Done_Queue.Is_Empty
        or else (Working and then Now < Scan.Handed_At + Hand_Over_Interval)
      then
         return;
      end if;
      Taken.Move (Scan.Done_Queue);
      Scan.Handed_At := Now;
   end Take_Due;

   function Targets_Set_For (Scan : Session; Rows, Selection : Natural) return Boolean is
     (Scan.Set_For_Rows = Rows and then Scan.Set_For_Selection = Selection);

   procedure Note_Targets_Set_For (Scan : in out Session; Rows, Selection : Natural) is
   begin
      Scan.Set_For_Rows := Rows;
      Scan.Set_For_Selection := Selection;
   end Note_Targets_Set_For;

   function Is_Active (Scan : Session) return Boolean is
   begin
      return Files.Jobs.Process.Active (Scan.Job);
   end Is_Active;

   procedure Request (Scan : in out Session; Path : String) is
      Paths : Files.Types.String_Vectors.Vector;
   begin
      Paths.Append (To_Unbounded_String (Path));
      Set_Targets (Scan, Paths);
   end Request;

   procedure Run_Helper (Directory : String) is
      Paths : constant Files.Types.String_Vectors.Vector :=
        Read_Request (Hostkit.Fs.Join (Directory, Files.Jobs.Process.Request_File));
   begin
      for Index in 1 .. Natural (Paths.Length) loop
         exit when Files.Jobs.Context.Cancelled;
         declare
            use type Ada.Real_Time.Time;
            Published_At : Ada.Real_Time.Time := Ada.Real_Time.Clock;

            --  The totals so far, published a few times a second under the
            --  directory's progress name for the window to show growing. A
            --  publish that fails (the window reading the last one, on
            --  Windows) is only a number not updated: the next one follows.
            procedure Progress (So_Far : Files.File_System_Types.Directory_Size_Result) is
               Now : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;

               procedure Write_So_Far (Stream : not null access Ada.Streams.Root_Stream_Type'Class) is
               begin
                  Write_Result (Stream, So_Far);
               end Write_So_Far;
            begin
               if Now < Published_At + Progress_Interval then
                  return;
               end if;
               Published_At := Now;
               Files.Jobs.Records.Publish_Result (Directory, Write_So_Far'Access, Name => Progress_Name (Index));
            exception
               when Swallowed : others =>
                  Files.Diagnostics.Note (Swallowed, "Files.Folder_Size");
            end Progress;

            procedure Write (Stream : not null access Ada.Streams.Root_Stream_Type'Class) is
            begin
               Write_Result
                 (Stream,
                  Files.File_System.Directory_Size (To_String (Paths (Index)), On_Progress => Progress'Access));
            end Write;
         begin
            --  Published whole: the window reads a result only once it has
            --  this name.
            Files.Jobs.Records.Publish_Result (Directory, Write'Access, Name => Result_Name (Index));
         end;
      end loop;
   end Run_Helper;
end Files.Folder_Size.Measuring;
