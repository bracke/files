with Ada.Directories;
with Ada.Real_Time;
with Ada.Strings.Unbounded;
with Files.Diagnostics;
with Files.File_System_Types;
with Files.IO.Directory_States;
with Files.IO.Exclusive_Streams;
with Files.IO.Fs_Primitives;
with Files.IO.Lease_Streams;
with Files.IO.Record_Fields;
with Files.Jobs.Context;
with Files.Jobs.Records;
with Files.Jobs.Transports;
with Files.Path_Checks;
with Files.Protocol_Names;
with Hostkit.Fs;
with Hostkit.Parent_Watch;
with Hostkit.Watch;

package body Files.Jobs.Folder_Watch is
   use Ada.Strings.Unbounded;
   use type Ada.Directories.File_Kind;

   Max_Path_Length : constant := Files.IO.Record_Fields.Max_Path_Length;
   Request_Header  : constant String := "files-watch-request-1";

   function Path_Is_Consistent (Path : String) return Boolean is
     (Path'Length <= Max_Path_Length
      and then Files.Path_Checks.Valid_Absolute_Path (Path));

   procedure Write_Request
     (Stream : not null access Ada.Streams.Root_Stream_Type'Class;
      Path   : String) is
   begin
      String'Output (Stream, Request_Header);
      Files.IO.Record_Fields.Output_String (Stream, Path, Max_Path_Length);
   end Write_Request;

   function Post_Notification (Directory : String) return Boolean is
      File   : Files.IO.Exclusive_Streams.Output_Stream;
      Target : constant String := Hostkit.Fs.Join (Directory, Files.Protocol_Names.Changed_File);

      --  refusal-safe: a marker not seen is made exclusively, which cannot
      --  write over one; a hint lost is given again by the next poll.
      function Posted return Boolean is
        (not Hostkit.Fs.Is_Link (Target)
         --  refusal-safe: as above.
         and then Files.IO.Fs_Primitives.Exists (Target)
         and then Files.IO.Fs_Primitives.Kind (Target) = Ada.Directories.Ordinary_File);
   begin
      --  One unread marker says it all: the window re-reads the folder, not
      --  the events. And it is made in place, with no sync: it carries no
      --  data, and a crash loses only a hint the next poll gives again. As a
      --  durable publish it cost two fsyncs per event under steady writes.
      if Posted then
         return True;
      end if;
      Files.IO.Exclusive_Streams.Create (File, Target);
      Files.IO.Exclusive_Streams.Close (File);
      return True;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Jobs.Folder_Watch");
         Files.IO.Exclusive_Streams.Close_Safely (File);
         --  Made meanwhile by nobody else, but answer by what is there.
         return Posted;
   end Post_Notification;

   procedure Read_Body
     (Stream : not null access Ada.Streams.Root_Stream_Type'Class;
      Path   : out Unbounded_String) is
   begin
      Path := To_Unbounded_String (Files.IO.Record_Fields.Input_String (Stream, Max_Path_Length));
   end Read_Body;

   function Request_Is_Consistent (Path : Unbounded_String) return Boolean is
     (Path_Is_Consistent (To_String (Path)));

   function Read_Record_Of is new Files.IO.Lease_Streams.Read_Record
     (Unbounded_String, Read_Body, Request_Is_Consistent);

   function Read_Request (Path : String) return Unbounded_String is
     (Read_Record_Of (Path, Request_Header, Long_Long_Integer (Files.Jobs.Records.Max_Transport_Bytes)));

   --  Watch the folder Directory's request names, posting each change.
   procedure Watch_Until_Cancelled (Directory : String) is
      use type Ada.Real_Time.Time;
      use type Ada.Real_Time.Time_Span;
      Watch : Hostkit.Watch.Watch_State;
      Pending : Boolean := False;
      Watched : Unbounded_String;
      --  Where the watch does not hear a file being written (macOS, Windows,
      --  a filesystem with no notifications), this helper re-reads the
      --  folder's signature itself and posts a change when it moved: one stat
      --  per entry here, instead of the window starting a helper, a
      --  transport and four fsyncs for every timed re-read.
      Polls_Itself : Boolean := False;
      Last_State   : Files.File_System_Types.Directory_Signature;
      Next_Scan    : Ada.Real_Time.Time := Ada.Real_Time.Time_First;

      --  A second, and a second more per 20,000 entries.
      function Scan_Gap (Entries : Natural) return Ada.Real_Time.Time_Span is
        (Ada.Real_Time.Seconds (1) + Ada.Real_Time.Milliseconds (Natural'Min (Entries, 1_000_000) / 20));
   begin
      Watched := Read_Request (Hostkit.Fs.Join (Directory, Files.Protocol_Names.Request_File));
      Hostkit.Watch.Watch_Path (Watch, To_String (Watched));
      Polls_Itself := not (Hostkit.Watch.Is_Active (Watch) and then Hostkit.Watch.Sees_File_Writes);
      if Polls_Itself then
         Last_State := Files.IO.Directory_States.Directory_State (To_String (Watched));
         Next_Scan := Ada.Real_Time.Clock + Scan_Gap (Last_State.Entry_Count);
      end if;
      --  Tell the window its timed re-read can relax (Files.Refresh.Watch.Watch_Is_Native): this
      --  helper reports what the listing shows, file growth included, either
      --  from the watch or from its own re-reads.
      declare
         Marker : Files.IO.Exclusive_Streams.Output_Stream;
      begin
         Files.IO.Exclusive_Streams.Create
           (Marker, Hostkit.Fs.Join (Directory, Files.Protocol_Names.Native_Watch_File));
         Files.IO.Exclusive_Streams.Close (Marker);
      exception
         when Swallowed : others =>
            Files.IO.Exclusive_Streams.Close_Safely (Marker);
            Files.Diagnostics.Note (Swallowed, "Files.Jobs.Folder_Watch");
      end;
      loop
         exit when Files.Jobs.Context.Cancelled;
         if Hostkit.Watch.Poll (Watch) then
            Pending := True;
         end if;
         if Polls_Itself and then Ada.Real_Time.Clock >= Next_Scan then
            declare
               State : constant Files.File_System_Types.Directory_Signature :=
                 Files.IO.Directory_States.Directory_State (To_String (Watched));
            begin
               --  Moved, or became readable or unreadable; a folder that
               --  stays unreadable (no state either time) is not a change.
               if (State.Taken or else Last_State.Taken)
                 and then not Files.File_System_Types.Same_State (State, Last_State)
               then
                  Pending := True;
                  Last_State := State;
               end if;
               Next_Scan := Ada.Real_Time.Clock + Scan_Gap (State.Entry_Count);
            end;
         end if;
         if Pending and then Post_Notification (Directory) then
            Pending := False;
         end if;
         delay 0.05;
      end loop;
      Hostkit.Watch.Release (Watch);
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Jobs.Folder_Watch");
         Hostkit.Watch.Release (Watch);
   end Watch_Until_Cancelled;

   function Run_Helper (Directory : String) return Boolean is
      Owner : Files.Jobs.Transports.Lease;
   begin
      if Files.Jobs.Transports.Recorded_Identity (Directory) = ""
        or else not Files.Jobs.Transports.Join_Helper (Directory, Owner)
      then
         return False;
      end if;
      Files.Jobs.Context.Initialize (Directory);
      --  The other helpers finish on their own, and a transfer must outlive a
      --  crashed window for its recovery to mean anything. A watcher loops
      --  until cancelled and serves only its window, so a window that died
      --  without cancelling it would leave it polling forever. Where the host
      --  cannot arrange it, cancellation still ends it.
      declare
         Ignored : constant Boolean := Hostkit.Parent_Watch.End_With_Parent;
         pragma Unreferenced (Ignored);
      begin
         Watch_Until_Cancelled (Directory);
      end;
      return True;
   end Run_Helper;

end Files.Jobs.Folder_Watch;
