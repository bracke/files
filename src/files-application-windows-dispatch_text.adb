separate (Files.Application.Windows)
   procedure Dispatch_Text
     (Runtime : in out Runtime_Window;
      Text    : String)
   is
      Result : Files.Interaction.Interaction_Result;
   begin
      --  When the grid owns the keyboard this run feeds type-ahead; stamp the
      --  activity time so the inactivity timeout below measures from the last
      --  keystroke rather than from the previous field edit.
      if Files.Model.Focus (Runtime.Model) = Files.UI_Types.Focus_None then
         Runtime.Type_Ahead_Input_At := Ada.Real_Time.Clock;
      end if;

      --  The edit or type-ahead move is in the model, which the next frame
      --  draws: a character leaves the window nothing to follow up.
      Files.Interaction.Append_Text
        (Runtime.Model, Runtime.Settings, To_String (Runtime.Settings_Path), Text, Result);
   end Dispatch_Text;
