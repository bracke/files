separate (Files.Application.Windows)
   procedure Dispatch_Click_Action
     (Runtime  : in out Runtime_Window;
      Action   : Files.Input_Actions.Input_Action;
      Modifiers : Guikit.Input.Modifier_Set)
   is
      Result : Files.Interaction.Interaction_Result;
      Armed  : Boolean;
   begin
      --  A drag's begin arms the gesture the window layer tracks frame by
      --  frame (Gestures); every other action goes to the model.
      Gestures.Arm (Runtime, Action, Armed);
      if Armed then
         return;
      end if;

      Files.Interaction.Apply_Input_Action
        (Model             => Runtime.Model,
         Settings          => Runtime.Settings,
         Settings_Path     => To_String (Runtime.Settings_Path),
         Action            => Action,
         Modifiers         => Modifiers,
         Result            => Result);
      Flush_System_Clipboard (Runtime);
   end Dispatch_Click_Action;
