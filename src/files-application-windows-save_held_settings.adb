with Files.Application.Window_Policy;
separate (Files.Application.Windows)
--  Write what a wheel zoom, a held zoom chord or a held settings step put
--  in force once they have rested (Window_Policy.Held_Save_Due), or with
--  Force at once (another input comes first, a window closing); nothing
--  when no save is deferred. A Closing window's write follows nothing it
--  takes in (Controller.Persist_Held_Settings).
procedure Save_Held_Settings (Runtime : in out Runtime_Window; Force : Boolean; Closing : Boolean := False) is
begin
   if not Window_Policy.Held_Save_Due
            (Deferred  => Files.Model.Held_Save_Is_Deferred (Runtime.Model),
             Force     => Force,
             Repeating => Runtime.Handle /= null and then Runtime.Handle.Key_Held,
             Now       => Ada.Real_Time.Clock,
             Held_At   => Runtime.Held_At)
   then
      return;
   end if;
   --  Every accepted step is in force already (the folder read again
   --  where one needed it): what is written is the settings in force,
   --  never the pane's draft again. The controller takes the deferral.
   Files.Controller.Persist_Held_Settings
     (Runtime.Model, Runtime.Settings, To_String (Runtime.Settings_Path), Closing => Closing);
end Save_Held_Settings;
