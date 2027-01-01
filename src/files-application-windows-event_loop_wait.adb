with Files.Model.Jobs;
with Files.Model.Playback;
with Files.Application.Window_Policy;
separate (Files.Application.Windows)
   function Event_Loop_Wait (Runtime_Windows : Runtime_Window_Vectors.Vector) return Duration is
      Pending : Files.Application.Window_Policy.Pending_List (1 .. Natural (Runtime_Windows.Length));
      Open    : Natural := 0;
      Film    : Boolean := False;

      function Runs_A_Job (Model : Files.Model.Window_Model) return Boolean is
        (Files.Model.Jobs.Foreground_Job_Is_Active (Model) and then Files.Model.Jobs.Background_Transfers (Model));

      --  Whether a tab put away, the active one aside, runs a job.
      function Any_Runs_A_Job (Tabs : Model_Vectors.Vector; Active : Positive) return Boolean is
        (for some Index in Tabs.First_Index .. Tabs.Last_Index => Index /= Active and then Runs_A_Job (Tabs (Index)));
   begin
      --  Gather what each open window has pending; the fold (tested in the
      --  suite) decides the wait.
      for Runtime of Runtime_Windows loop
         if Runtime.Handle /= null then
            Open := Open + 1;
            Film := Film
              or else (Files.Model.Playback.Is_Film (Runtime.Model)
                       and then Files.Model.Playback.Is_Playing (Runtime.Model));
            Pending (Open) :=
              (Background_Paste =>
                 Runs_A_Job (Runtime.Model)
                 or else Any_Runs_A_Job (Runtime.Tabs, Runtime.Active_Tab)
                 or else (Runtime.Split
                          and then (Runs_A_Job (Runtime.Other.Model)
                                    or else Any_Runs_A_Job (Runtime.Other.Tabs, Runtime.Other.Active_Tab))),
               Mouse_Ready      =>
                 (if Runtime.Handle.Pending_Middle.Is_Empty
                  then Guikit.Input.Mouse_Buttons.Ready_At (Runtime.Handle.Pending_Mouse)
                  else Runtime.Handle.Pending_Middle.First_Element.At_Time));
         end if;
      end loop;
      return
        Files.Application.Window_Policy.Fold
          (Now     => Ada.Real_Time.Clock,
           Windows => Pending (1 .. Open),
           Limit   => (if Film then Film_Wait_Timeout else Event_Wait_Timeout),
           Prompt  => Paste_Wait_Timeout);
   end Event_Loop_Wait;
