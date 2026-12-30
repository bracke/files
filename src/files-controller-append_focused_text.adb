separate (Files.Controller)
   function Append_Focused_Text
     (Model : in out Files.Model.Window_Model;
      Text  : String)
      return Controller_Result
   is
      Old_Text : constant String := Files.Model.Focused_Text (Model);
      From, To : Natural;
   begin
      --  Printable characters arrive through GLFW's character callback rather
      --  than the normal key translator. The overlay on top contains them
      --  unless it is a text overlay with its own field focused, even when a
      --  field underneath still holds model focus.
      if Text = "" or else Files.Model.Character_Input_Is_Contained (Model) then
         return Make_Result (Controller_Ignored);
      end if;

      --  With no text field focused the file grid owns the keyboard: bare
      --  printable characters drive type-to-select instead of editing a field.
      --  Modifier combinations (Ctrl/Alt shortcuts) never reach here because the
      --  GLFW character callback only emits printable text, so shortcuts stay on
      --  the command path.
      if Files.Model.Focus (Model) = Files.UI_Types.Focus_None then
         --  The selected item's details follow on the window's next poll
         --  (Window_Polls.Poll_Selected_Item_Extra), as for every selection.
         declare
            Matched : Boolean;
         begin
            Files.Model.Selection.Type_Ahead_Input (Model, Text, Matched);
            return Make_Result (if Matched then Controller_Selection_Moved else Controller_Ignored);
         end;
      end if;

      --  An open dropdown list in the settings takes a letter as a jump.
      if Files.Model.Focus (Model) = Files.UI_Types.Focus_Settings_Input
        and then Files.Model.Settings_Pane.List_Is_Open (Model)
      then
         Files.Model.Settings_Pane.Type_In_List (Model, Text);
         return Make_Result (Controller_Text_Updated);
      end if;

      --  The regexp helper's open list does too, and a button or a box of its
      --  takes no text.
      if Files.Model.Focus (Model) = Files.UI_Types.Focus_Regexp_Helper
        and then not Files.Model.Regexp_Helper.In_Text (Model)
      then
         if not Files.Model.Regexp_Helper.List_Is_Open (Model) then
            return Make_Result (Controller_Ignored);
         end if;
         Files.Model.Regexp_Helper.Type_In_List (Model, Text);
         return Make_Result (Controller_Text_Updated);
      end if;

      --  Rename edits broadcast to every synchronized caret rather than the
      --  single focused buffer.
      if Files.Model.Focus (Model) = Files.UI_Types.Focus_Rename_Input then
         return
           Make_Result
             (if Files.Model.Rename.Insert_At_Carets (Model, Text)
              then Controller_Text_Updated
              else Controller_Ignored);
      end if;

      --  What is selected gives way to the text.
      Files.Model.Field_Selection.Selected_Range (Model, From, To);
      Replace_Focused_Text
        (Model, Old_Text (Old_Text'First .. Old_Text'First + From - 1) & Text
                & Old_Text (Old_Text'First + To .. Old_Text'Last));
      Files.Model.Set_Text_Cursor_Position (Model, From + Text'Length);
      return Make_Result (Controller_Text_Updated);
   end Append_Focused_Text;
