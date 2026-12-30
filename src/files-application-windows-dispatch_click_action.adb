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

      --  Nor does a press on a scrollbar an overlay keeps itself go further.
      if Action.Kind in Files.Input_Actions.Settings_Click_Input_Action
                      | Files.Input_Actions.Regexp_Click_Input_Action
                      | Files.Input_Actions.Command_Result_Click_Input_Action
      then
         Runtime.Scrollbar_Drag_Target :=
           Files.Controller.Press_Overlay_Scrollbar (Runtime.Model, Action.Click_X, Action.Click_Y);
         Runtime.Scrollbar_Drag_Anchor := 0;
         if Files.Input_Actions."/=" (Runtime.Scrollbar_Drag_Target, Files.Input_Actions.No_Scroll_Target) then
            return;
         end if;
      end if;

      Files.Interaction.Apply_Input_Action
        (Model             => Runtime.Model,
         Settings          => Runtime.Settings,
         Settings_Path     => To_String (Runtime.Settings_Path),
         Action            => Action,
         Modifiers         => Modifiers,
         Result            => Result);

      --  A press in a text field begins a selection the pointer's moves
      --  extend while the button is held (Gestures.Update); so does one that
      --  gave a text in the settings the keyboard, which a second then finds
      --  focused.
      declare
         Pressed : constant Files.Input_Actions.Input_Action :=
           Files.Interaction.Overlay_Text_Click (Runtime.Model, Action);
      begin
         if Pressed.Kind = Files.Input_Actions.Text_Click_Input_Action then
            --  A double click chose a word: the pointer at rest must not
            --  take it back to a caret.
            Runtime.Field_Select := (if Pressed.Select_Word then Files.UI_Types.Focus_None else Pressed.Focus_Target);
            Runtime.Field_Select_Moved := False;
            Runtime.Rename_Select_Item := Pressed.Field_Item;
            Runtime.Rename_Select_Last := Pressed.Cursor_Position;
            if Action.Kind /= Files.Input_Actions.Text_Click_Input_Action then
               Runtime.Field_Click := Pressed.Focus_Target;
            end if;
         end if;
      end;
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
