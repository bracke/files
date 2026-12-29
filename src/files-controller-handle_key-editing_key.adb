separate (Files.Controller.Handle_Key)
procedure Editing_Key (Handled : out Boolean; Result : out Controller_Result) is
   --  The caret moves of a focused text field.
   type Caret_Move is (Word_Left, Word_Right, Char_Left, Char_Right, To_Home, To_End);

   --  Move the focused field's caret: every caret of a multi-rename at once,
   --  otherwise the field's single caret. Text_Updated when a caret moved,
   --  Ignored when it was already there.
   function Move_Caret (Move : Caret_Move; Extend : Boolean := False) return Controller_Result is
      Old_Position : constant Natural := Files.Model.Text_Cursor_Position (Model);
      Selected     : constant Boolean := Files.Model.Field_Selection.Selected_Text (Model) /= "";
   begin
      if Files.Model.Focus (Model) = Files.UI_Types.Focus_Rename_Input then
         return
           Make_Result
             (if (case Move is
                    when Word_Left  =>
                      Files.Model.Rename.Move_All_Carets
                        (Model, Guikit.Input.Move_Left, By_Word => True, Extend => Extend),
                    when Word_Right =>
                      Files.Model.Rename.Move_All_Carets
                        (Model, Guikit.Input.Move_Right, By_Word => True, Extend => Extend),
                    when Char_Left  =>
                      Files.Model.Rename.Move_All_Carets (Model, Guikit.Input.Move_Left, Extend => Extend),
                    when Char_Right =>
                      Files.Model.Rename.Move_All_Carets (Model, Guikit.Input.Move_Right, Extend => Extend),
                    when To_Home    => Files.Model.Rename.Set_All_Carets_Home (Model, Extend => Extend),
                    when To_End     => Files.Model.Rename.Set_All_Carets_End (Model, Extend => Extend))
              then Controller_Text_Updated
              else Controller_Ignored);
      end if;

      if Extend then
         declare
            Text : constant String := Files.Model.Focused_Text (Model);
         begin
            Files.Model.Field_Selection.Extend_To
              (Model,
               (case Move is
                   when To_Home => 0,
                   when To_End  => Text'Length,
                   when others  =>
                     Guikit.Bidi.Caret_Step
                       (Text, Old_Position,
                        Rightward => Move in Word_Right | Char_Right,
                        By_Word   => Move in Word_Left | Word_Right)));
         end;
         return Changed_Result (Old_Position, Files.Model.Text_Cursor_Position (Model), Controller_Text_Updated);
      end if;

      case Move is
         when Word_Left =>
            Files.Model.Set_Text_Cursor_Position
              (Model,
               Guikit.Bidi.Caret_Step
                 (Files.Model.Focused_Text (Model), Old_Position, Rightward => False, By_Word => True));
         when Word_Right =>
            Files.Model.Set_Text_Cursor_Position
              (Model,
               Guikit.Bidi.Caret_Step
                 (Files.Model.Focused_Text (Model), Old_Position, Rightward => True, By_Word => True));
         when Char_Left =>
            Files.Model.Move_Text_Cursor (Model, Guikit.Input.Move_Left);
         when Char_Right =>
            Files.Model.Move_Text_Cursor (Model, Guikit.Input.Move_Right);
         when To_Home =>
            Files.Model.Set_Text_Cursor_Position (Model, 0);
         when To_End =>
            Files.Model.Set_Text_Cursor_Position (Model, Files.Model.Focused_Text (Model)'Length);
      end case;
      --  A caret already there still ends what was selected.
      if Selected then
         Files.Model.Field_Selection.Deselect_All (Model);
         return Make_Result (Controller_Text_Updated);
      end if;
      return Changed_Result (Old_Position, Files.Model.Text_Cursor_Position (Model), Controller_Text_Updated);
   end Move_Caret;
   Plain         : constant Boolean := Modifiers = Guikit.Input.No_Modifiers;
   Renaming      : constant Boolean := Files.Model.Focus (Model) = Files.UI_Types.Focus_Rename_Input;
   --  A field whose text can be selected; Shift held with a caret key does.
   Selecting     : constant Boolean := Renaming or else Files.Model.Field_Selection.Is_Offered (Model);
   Shift_Only    : constant Boolean :=
     Selecting and then Modifiers = Guikit.Input.Modifier_Set'[Guikit.Input.Shift_Key => True, others => False];
   Control_Shift : constant Boolean :=
     Selecting
     and then Modifiers
              = Guikit.Input.Modifier_Set'[Guikit.Input.Shift_Key | Guikit.Input.Control_Key => True, others => False];
   --  A text field has the keyboard; the palette's query field has no caret
   --  of its own to move (its arrows move the result highlight).
   Field_Focused : constant Boolean := Files.Model.Focus (Model) /= Files.UI_Types.Focus_None;
   Caret_Field   : constant Boolean :=
     Field_Focused and then Files.Model.Focus (Model) /= Files.UI_Types.Focus_Command_Palette;
begin
   Handled := True;
   case Key is
      when Guikit.Input.Key_Return =>
         if Plain then
            Result := Commit_Focused_Text (Model, Settings, Modifiers);
            return;
         elsif not Field_Focused then
            Result := Execute_Non_Settings_Command
              (Files.Commands.Open_Selected_Items_Command, Model, Settings, Modifiers);
            return;
         end if;
      when Guikit.Input.Key_Backspace | Guikit.Input.Key_Delete =>
         if Field_Focused and then (Plain or else Control_Only) then
            Result := Delete_Focused_Text
              (Model,
               (if Key = Guikit.Input.Key_Backspace then Delete_Backward else Delete_Forward),
               By_Word => Control_Only);
            return;
         end if;
      when Guikit.Input.Key_Left | Guikit.Input.Key_Right =>
         if Field_Focused and then Control_Only then
            Result := Move_Caret (if Key = Guikit.Input.Key_Left then Word_Left else Word_Right);
            return;
         elsif Caret_Field and then Plain then
            Result := Move_Caret (if Key = Guikit.Input.Key_Left then Char_Left else Char_Right);
            return;
         elsif Shift_Only then
            Result := Move_Caret ((if Key = Guikit.Input.Key_Left then Char_Left else Char_Right), Extend => True);
            return;
         elsif Control_Shift then
            Result := Move_Caret ((if Key = Guikit.Input.Key_Left then Word_Left else Word_Right), Extend => True);
            return;
         end if;
      --  Ctrl+A in a text field selects its text, not the folder's items.
      when Guikit.Input.Key_A =>
         if Selecting and then not Renaming and then (Control_Only or else Control_Shift) then
            if Control_Only then
               Files.Model.Field_Selection.Select_All (Model);
            else
               Files.Model.Field_Selection.Deselect_All (Model);
            end if;
            Result := Make_Result (Controller_Text_Updated);
            return;
         elsif Control_Only and then Renaming then
            Result :=
              Make_Result
                (if Files.Model.Rename.Select_All (Model) then Controller_Text_Updated else Controller_Ignored);
            return;
         --  And Ctrl+Shift+A (Deselect All) ends that selection, not the items'.
         elsif Control_Shift and then Renaming then
            Result :=
              Make_Result
                (if Files.Model.Rename.Deselect_All (Model) then Controller_Text_Updated else Controller_Ignored);
            return;
         end if;
      when Guikit.Input.Key_Home | Guikit.Input.Key_End =>
         if Caret_Field and then Plain then
            Result := Move_Caret (if Key = Guikit.Input.Key_Home then To_Home else To_End);
            return;
         elsif Shift_Only then
            Result := Move_Caret ((if Key = Guikit.Input.Key_Home then To_Home else To_End), Extend => True);
            return;
         end if;
      --  Ctrl+C and Ctrl+X in a text field with text selected copy and cut
      --  that text, not the folder's items.
      when Guikit.Input.Key_C | Guikit.Input.Key_X =>
         if Control_Only and then Selecting then
            declare
               Chosen : constant String :=
                 (if Renaming then Files.Model.Rename.Selected_Text (Model)
                  else Files.Model.Field_Selection.Selected_Text (Model));
            begin
               if Chosen /= "" then
                  Files.Model.Clipboard.Set_System_Request (Model, Chosen);
                  if Key = Guikit.Input.Key_X then
                     Result := Delete_Focused_Text (Model, Delete_Backward, By_Word => False);
                  else
                     Result := Make_Result (Controller_Text_Updated);
                  end if;
                  return;
               end if;
            end;
         end if;
      --  Ctrl+V in any text field pastes the clipboard's text, which only the
      --  window can read.
      when Guikit.Input.Key_V =>
         if Control_Only and then Field_Focused then
            Result := Make_Result (Controller_Needs_Clipboard_Text);
            return;
         end if;
      when others =>
         null;
   end case;
   Handled := False;
   Result := Make_Result (Controller_Ignored);
end Editing_Key;
