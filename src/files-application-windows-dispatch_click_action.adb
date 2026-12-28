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

      --  A press in a rename field begins a selection the pointer's moves
      --  extend while the button is held (Gestures.Update).
      if Action.Kind = Files.Input_Actions.Text_Click_Input_Action
        and then Action.Focus_Target = Files.UI_Types.Focus_Rename_Input
      then
         --  A double click chose a word: the pointer at rest must not
         --  take it back to a caret.
         Runtime.Rename_Select_Item := (if Action.Select_Word then 0 else Action.Field_Item);
         Runtime.Rename_Select_Last := Action.Cursor_Position;
      end if;
      --  A press on a preview's text begins one too, by what it chose.
      if Action.Kind = Files.Input_Actions.Preview_Text_Input_Action then
         Runtime.Preview_Select := True;
         Runtime.Preview_Select_Path := To_Unbounded_String (Files.Model.Quick_Look.Path (Runtime.Model));
         Runtime.Preview_Select_X := Runtime.Press_X;
         Runtime.Preview_Select_Y := Runtime.Press_Y;
         Runtime.Preview_Select_Scroll := Natural'Last;
         Runtime.Preview_Scroll_At := Ada.Real_Time.Clock;
      end if;
   end Dispatch_Click_Action;
