with Ada.Strings.Unbounded;
with Files.Controller;
with Files.Model.Jobs;
with Files.IO.Errors;
with Files.Operation_Results;
with Files.Operations;
with Files.Jobs.Process;
with Files.Application.Window_Polls;

package body Files.Application.Windows.Watch is
   use type Ada.Real_Time.Time;

   --  How often a folder without a native watch is re-read for changes.
   File_Watch_Poll_Interval : constant Ada.Real_Time.Time_Span := Ada.Real_Time.Seconds (1);
   --  With the watch helper reporting changes (Watch_Is_Native), the re-read
   --  only covers what it can miss (a change made over the network to a
   --  mounted folder).
   --  Each re-read stats every entry, so in a large folder it is not free.
   Native_Watch_Poll_Interval : constant Ada.Real_Time.Time_Span := Ada.Real_Time.Seconds (10);
   --  How often thumbnails made by a read still running are looked for.
   Thumbnail_Poll_Interval : constant Ada.Real_Time.Time_Span := Ada.Real_Time.Milliseconds (150);

   function Drain_Native_Watch
     (Runtime : in out Runtime_Window)
      return Boolean is
   begin
      --  Native registration and storage reads happen in the helper process.
      Files.Refresh.Watch.Watch_Path
        (Runtime.Watch, Files.Model.Current_Path (Runtime.Model));

      return Files.Refresh.Watch.Poll_Watch (Runtime.Watch);
   end Drain_Native_Watch;

   procedure Advance_Put_Away (Runtime : in out Runtime_Window) is

      procedure Step (Model : in out Files.Model.Window_Model; Drawn : Boolean) is
         Before    : constant Natural := Files.Model.Settings_Revision (Model);
         Refreshed : Boolean;
         pragma Unreferenced (Refreshed);
      begin
         if Files.Model.Jobs.Foreground_Job_Is_Active (Model) then
            declare
               Seen : Files.Settings.Settings_Model := Runtime.Settings;
            begin
               Files.Controller.Advance_Foreground_Job
                 (Model, Runtime.Settings, Ada.Strings.Unbounded.To_String (Runtime.Settings_Path), Steps => 8);
               if Files.Model.Settings_Revision (Model) /= Before then
                  --  What it moved is in the window's settings now. The
                  --  shown model follows it as another window's change; the
                  --  other pane does in Panes.Tend, a tab as it is shown.
                  Files.Controller.Adopt_Shared_Settings (Runtime.Model, Seen, Runtime.Settings);
                  Runtime.Frame_Cache_Valid := False;
                  Runtime.Palette_Overlay_Built := False;
                  Runtime.Settings_Overlay_Built := False;
                  Runtime.Regexp_Overlay_Built := False;
                  --  Any other value than the shown model's revision hands
                  --  them to the other windows (Sync_Settings_Across_Windows).
                  Runtime.Synced_Settings_Revision :=
                    (if Files.Model.Settings_Revision (Runtime.Model) = 0 then 1 else 0);
               end if;
            end;
         elsif Drawn then
            Refreshed := Files.Refresh.Advance (Model, Runtime.Settings);
            Files.Refresh.Resume_Owed (Model, Runtime.Settings);
         end if;
      end Step;
   begin
      for Index in Runtime.Tabs.First_Index .. Runtime.Tabs.Last_Index loop
         if Index /= Runtime.Active_Tab then
            Step (Runtime.Tabs (Index), Drawn => False);
         end if;
      end loop;
      if Runtime.Split then
         Step (Runtime.Other.Model, Drawn => True);
         for Index in Runtime.Other.Tabs.First_Index .. Runtime.Other.Tabs.Last_Index loop
            if Index /= Runtime.Other.Active_Tab then
               Step (Runtime.Other.Tabs (Index), Drawn => False);
            end if;
         end loop;
      end if;
   end Advance_Put_Away;

   procedure Poll
     (Runtime : in out Runtime_Window)
   is
      Now    : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
      --  A failed refresh leaves its error on the model's error line, and an
      --  applied listing is drawn from the model: neither answer is needed.
      Result : Files.Operation_Results.Operation_Result;
      pragma Unreferenced (Result);
      Refreshed : Boolean;
      pragma Unreferenced (Refreshed);
   begin
      if Runtime.Handle = null then
         return;
      end if;
      if not Is_Live (Runtime) then
         Release_Window_Jobs (Runtime.Model, Runtime.Watch);
         return;
      end if;

      Advance_Put_Away (Runtime);

      --  A modal job stopped the read in flight when it began
      --  (Refresh.Owe_In_Flight); none starts while it runs.
      if Files.Model.Jobs.Foreground_Job_Is_Active (Runtime.Model) then
         return;
      end if;
      Refreshed := Files.Refresh.Advance (Runtime.Model, Runtime.Settings);
      if Now >= Runtime.Last_Thumbnail_Poll + Thumbnail_Poll_Interval then
         Runtime.Last_Thumbnail_Poll := Now;
         Files.Application.Window_Polls.Poll_Ready_Thumbnails (Runtime.Model);
      end if;
      Reveal_Pending_Selection (Runtime);
      Files.Refresh.Resume_Owed (Runtime.Model, Runtime.Settings);

      declare
         Changed     : constant Boolean := Drain_Native_Watch (Runtime);
         Load_Failed : constant Boolean :=
           Files.Model.Last_Error_Key (Runtime.Model) = Files.IO.Errors.Directory_Load_Key;
         Polled      : Boolean;
      begin
         --  A burst of writes is paced to one reload per gap, the last one
         --  owed and paid; a listing that cannot be read is retried slowly.
         case Files.Refresh.Watch.Watch_Step
           (Pacer       => Runtime.Watch_Pacing,
            Now         => Now,
            Changed     => Changed,
            Read_Active => Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Runtime.Model)),
            Load_Failed => Load_Failed,
            Poll_Due    =>
              Now >= Runtime.Last_Watch_Poll + File_Watch_Poll_Interval
              and then (not Files.Refresh.Watch.Watch_Is_Native (Runtime.Watch)
                        or else Now >= Runtime.Last_Watch_Poll + Native_Watch_Poll_Interval),
            Polled      => Polled)
         is
            when Files.Refresh.Watch.Watch_Refresh =>
               Result := Files.Operations.Refresh_If_Changed (Runtime.Model, Runtime.Settings);
            when Files.Refresh.Watch.Watch_Wait =>
               null;
         end case;
         if Polled then
            Runtime.Last_Watch_Poll := Now;
         end if;
      end;
   end Poll;

end Files.Application.Windows.Watch;
