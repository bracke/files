separate (Files.Controller.Handle_Key)
procedure Settings_Input_Key (Handled : out Boolean; Result : out Controller_Result) is
begin
   Handled := True;
   if Files.Model.Focus (Model) = Files.UI_Types.Focus_Settings_Input then
      if Files.Model.Settings_Pane.Is_Capturing (Model) then
         --  A Shortcut row is armed: every key is a chord to capture, not a
         --  navigation or shortcut, until the capture ends.
         Result := Capture_Settings_Shortcut (Model, Key, Modifiers);
         return;
      elsif Is_Close_Key and then Files.Model.Settings_Pane.List_Is_Open (Model) then
         --  The list alone; the next press closes the pane.
         Files.Model.Settings_Pane.Close_List (Model);
         Result := Make_Result (Controller_Text_Updated, Files.Commands.Toggle_Settings_Pane_Command);
         return;
      elsif Files.Model.Settings_Pane.Handle_List_Key (Model, Key, Modifiers) then
         --  A dropdown's: opening its list, moving in it, or a choice, which
         --  is saved as every other control's change is.
         Result := Applied_Settings_Change (Model);
         return;
      elsif Key = Guikit.Input.Key_Up and then Modifiers = Guikit.Input.No_Modifiers then
         Files.Model.Settings_Pane.Move_Focus (Model, -1);
         Result := Make_Result (Controller_Text_Updated, Files.Commands.Toggle_Settings_Pane_Command);
         return;
      elsif Key = Guikit.Input.Key_Down and then Modifiers = Guikit.Input.No_Modifiers then
         Files.Model.Settings_Pane.Move_Focus (Model, 1);
         Result := Make_Result (Controller_Text_Updated, Files.Commands.Toggle_Settings_Pane_Command);
         return;
      elsif (Key = Guikit.Input.Key_Left or else Key = Guikit.Input.Key_Right)
        and then Modifiers = Guikit.Input.No_Modifiers
        and then Files.Model.Settings_Pane.Focused_Kind (Model) not in Guikit.Settings_Panel.Text
      then
         --  Left/Right cycle the focused toggle/choice or step a number; the
         --  emitted change is applied to the draft. In a text field they move
         --  its caret (Editing_Key), as in every other field.
         Files.Model.Settings_Pane.Cycle_Choice (Model, Forward => Key = Guikit.Input.Key_Right);
         Result := Applied_Settings_Change (Model);
         return;
      elsif Key = Guikit.Input.Key_Tab
        and then not Modifiers (Guikit.Input.Control_Key)
        and then not Modifiers (Guikit.Input.Alt_Key)
        and then not Modifiers (Guikit.Input.Meta_Key)
      then
         --  Tab / Shift+Tab walk the fields like Down / Up, as in any dialog.
         Files.Model.Settings_Pane.Move_Focus (Model, (if Modifiers (Guikit.Input.Shift_Key) then -1 else 1));
         Result := Make_Result (Controller_Text_Updated, Files.Commands.Toggle_Settings_Pane_Command);
         return;
      elsif (Key = Guikit.Input.Key_Return or else Key = Guikit.Input.Key_Space)
        and then Modifiers = Guikit.Input.No_Modifiers
        and then Files.Model.Settings_Pane.Focused_Kind (Model) in Guikit.Settings_Panel.Buttons
      then
         --  Enter or Space presses a button row's ringed button, as a click
         --  does; Left and Right move the ring along the row.
         Files.Model.Settings_Pane.Press_Focused_Button (Model);
         Result := Applied_Settings_Change (Model);
         return;
      elsif Key = Guikit.Input.Key_Space
        and then Modifiers = Guikit.Input.No_Modifiers
        and then Files.Model.Settings_Pane.Focused_Kind (Model) in
          Guikit.Settings_Panel.Toggle | Guikit.Settings_Panel.Choice
      then
         --  Space flips a focused toggle or advances a choice; in a text
         --  field it stays a typed space.
         Files.Model.Settings_Pane.Cycle_Choice (Model, Forward => True);
         Result := Applied_Settings_Change (Model);
         return;
      elsif Key = Guikit.Input.Key_Tab
        and then Modifiers (Guikit.Input.Control_Key)
        and then not Modifiers (Guikit.Input.Alt_Key)
        and then not Modifiers (Guikit.Input.Meta_Key)
      then
         --  Ctrl+Tab / Ctrl+Shift+Tab switch between the section tabs -- the
         --  keyboard equivalent of clicking the tab switcher.
         Cycle_Settings_Section (Model, Forward => not Modifiers (Guikit.Input.Shift_Key));
         Result := Make_Result (Controller_Text_Updated, Files.Commands.Toggle_Settings_Pane_Command);
         return;
      elsif Key = Guikit.Input.Key_Return and then Modifiers = Guikit.Input.No_Modifiers then
         --  Enter on a focused Shortcut row arms press-to-capture (the
         --  keyboard equivalent of clicking it); otherwise fall through to the
         --  general Return handling below.
         Files.Model.Settings_Pane.Begin_Capture (Model);
         if Files.Model.Settings_Pane.Is_Capturing (Model) then
            Result := Make_Result (Controller_Text_Updated, Files.Commands.Toggle_Settings_Pane_Command);
            return;
         end if;
      end if;
   end if;
   Handled := False;
   Result := Make_Result (Controller_Ignored);
end Settings_Input_Key;
