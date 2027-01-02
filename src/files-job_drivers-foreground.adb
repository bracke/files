with Files.Operations.Paste;
with Files.Model.Jobs;
with Files.Model.Pasting;
with Files.Paste_States;
with Files.Operations;
with Ada.Strings.Unbounded;
with Files.Diagnostics;
with Files.Job_Drivers.Operation;
with Files.Jobs.Process;

package body Files.Job_Drivers.Foreground is

   function Advance
     (Model     : in out Files.Model.Window_Model;
      Settings  : Files.Settings.Settings_Model;
      Max_Items : Positive)
      return Files.Operation_Results.Operation_Result is
   begin
      case Files.Model.Jobs.Foreground_Job (Model) is
         when Files.Model.Paste_Job =>
            return Files.Operations.Paste.Advance_Paste_Execution (Model, Settings, Max_Items);
         when Files.Model.Operation_Job =>
            return Files.Job_Drivers.Operation.Advance (Model, Settings);
         when Files.Model.No_Foreground_Job =>
            return (Status => Files.Operation_Results.Operation_Success,
                    Path   => Ada.Strings.Unbounded.To_Unbounded_String (Files.Model.Current_Path (Model)),
                    others => <>);
      end case;
   end Advance;

   procedure Cancel (Model : in out Files.Model.Window_Model) is
   begin
      case Files.Model.Jobs.Foreground_Job (Model) is
         when Files.Model.Paste_Job =>
            Files.Operations.Paste.Cancel_Paste_Execution (Model);
         when Files.Model.Operation_Job =>
            --  Refused when no trustworthy marker could be written: it stays
            --  retryable, and a later Cancel asks again.
            begin
               Files.Jobs.Process.Cancel (Files.Model.Jobs.Background_Operation (Model));
            exception
               when Swallowed : others =>
                  Files.Diagnostics.Note (Swallowed, "Files.Job_Drivers.Foreground");
            end;
         when Files.Model.No_Foreground_Job =>
            null;
      end case;
   end Cancel;

   procedure Set_Paused (Model : in out Files.Model.Window_Model; Paused : Boolean) is

      --  Told through an object of its own: called on the model's answer
      --  inside a case expression, GNAT 15 finalizes that answer before the
      --  call, and no helper is told.
      procedure Tell (Job : Files.Jobs.Process.Session) is
      begin
         if Files.Jobs.Process.Set_Paused (Job, Paused) then
            Files.Model.Jobs.Set_Paused (Model, Paused);
         end if;
      end Tell;
   begin
      case Files.Model.Jobs.Foreground_Job (Model) is
         when Files.Model.Paste_Job         =>
            Tell (Files.Model.Pasting.Job (Model));
         when Files.Model.Operation_Job     =>
            Tell (Files.Model.Jobs.Background_Operation (Model));
         when Files.Model.No_Foreground_Job =>
            null;
      end case;
   end Set_Paused;

   procedure Begin_Waiting (Model : in out Files.Model.Window_Model; Settings : Files.Settings.Settings_Model) is
      Next : Files.Paste_States.Waiting_Paste;
   begin
      --  One that cannot begin says why and makes way for the next.
      while not Files.Model.Jobs.Foreground_Job_Is_Active (Model)
        and then not Files.Model.Pasting.Conflict_Is_Active (Model)
        and then Files.Model.Pasting.Has_Waiting (Model)
      loop
         Files.Model.Pasting.Take_Waiting (Model, Next);
         declare
            Begun : constant Files.Operation_Results.Operation_Result :=
              Files.Operations.Paste.Begin_Paste_To
                (Model, Settings, Next.Sources, Ada.Strings.Unbounded.To_String (Next.Destination),
                 Next.Mode, Next.From_Clipboard);
            pragma Unreferenced (Begun);
         begin
            null;
         end;
      end loop;
   end Begin_Waiting;

end Files.Job_Drivers.Foreground;
