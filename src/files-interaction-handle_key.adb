with Files.Model.Quick_Look;
separate (Files.Interaction)
   procedure Handle_Key
     (Model             : in out Files.Model.Window_Model;
      Settings          : in out Files.Settings.Settings_Model;
      Settings_Path     : String;
      Key               : Guikit.Input.Key_Code;
      Modifiers         : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers;
      Result            : out Interaction_Result;
      Tree_Page_Rows    : Natural := 0;
      Repeated          : Boolean := False)
   is
      --  Ctrl (Shift allowed for '+') without Alt/Meta drives keyboard zoom.
      Zoom_Modifier : constant Boolean :=
        Modifiers (Guikit.Input.Control_Key)
          and then not Modifiers (Guikit.Input.Alt_Key)
          and then not Modifiers (Guikit.Input.Meta_Key);
      Zoom_Chord    : constant Boolean :=
        Zoom_Modifier
          and then Key in Guikit.Input.Key_Equal
                        | Guikit.Input.Key_Minus
                        | Guikit.Input.Key_0;
      Zoom_Allowed  : constant Boolean :=
        not Files.Model.Input_Owning_Overlay_Is_Open (Model);
      --  A focused text field edits the text, which keeps its reading order
      --  in a mirrored window: its arrows move the caret as they point. So
      --  does a text field of the settings pane (not while it captures a
      --  chord). The palette's query has no caret to move: its arrows move
      --  the result highlight, laid out as the rest.
      Editing_Text  : constant Boolean :=
        (Files.Model.Focus (Model) in Files.UI_Types.Focus_Path_Input | Files.UI_Types.Focus_Filter_Input
                                    | Files.UI_Types.Focus_Rename_Input | Files.UI_Types.Focus_Ownership_Input
         and then not Files.Model.Input_Owning_Overlay_Is_Open (Model))
        or else Files.Model.Focus (Model) = Files.UI_Types.Focus_Preview_Search
        or else Files.Model.Regexp_Helper.In_Text (Model)
        or else (Files.Model.Focus (Model) = Files.UI_Types.Focus_Settings_Input
                 and then Files.Model.Settings_Pane.Focused_Kind (Model) in Guikit.Settings_Panel.Text
                 and then not Files.Model.Settings_Pane.Is_Capturing (Model));
      --  A Space that presses a button or a box of the regexp helper: what
      --  has the keyboard after it may be a field, which must not get it.
      Pressed_Control : constant Boolean :=
        Files.Model.Focus (Model) = Files.UI_Types.Focus_Regexp_Helper
        and then not Files.Model.Regexp_Helper.In_Text (Model);
      --  In a mirrored (right-to-left) window everything else is laid out
      --  the other way round -- the grid, the tree, menus, the toolbar's
      --  Back and Forward -- so Left and Right trade meanings.
      Laid_Out_Key  : constant Guikit.Input.Key_Code :=
        (if not Guikit.Mirroring.Mirrored_Layout or else Editing_Text then Key
         elsif Key = Guikit.Input.Key_Left then Guikit.Input.Key_Right
         elsif Key = Guikit.Input.Key_Right then Guikit.Input.Key_Left
         else Key);
   begin
      --  Start from a clean result so no flag leaks from a previous call when a
      --  caller reuses the same Result object across keystrokes.
      Result := (others => <>);
      --  Noted for the dispatch's settings steps (Save_Settings), and
      --  cleared again before each return below.
      Files.Controller.Note_Key_Repeat (Model, Repeated);
      --  Keyboard zoom is handled on this pure seam, not in the controller.
      --  Ctrl+'=' / Ctrl+'+' enlarges the shown view's items, Ctrl+'-'
      --  shrinks them, and Ctrl+0 gives them their own size again, through
      --  Apply_Icon_Zoom as Ctrl+wheel does; the window's text keeps its size.
      --  Over an open preview the chords zoom the preview, not the text size.
      if Zoom_Chord and then Files.Model.Quick_Look.Is_Open (Model) then
         Files.Controller.Zoom_Preview
           (Model,
            (case Key is
                when Guikit.Input.Key_Equal => 1,
                when Guikit.Input.Key_Minus => -1,
                when others                 => Integer'First));
         Result.Clear_Pending_Text := True;
         Files.Controller.Note_Key_Repeat (Model, False);
         Finish_Dispatch (Model, Settings, Settings_Path, Result);
         return;
      end if;
      if Zoom_Chord and then Zoom_Allowed then
         --  A held chord's repeats are put in force only and their save
         --  deferred, written once the keys rest (the window's
         --  Save_Held_Settings, as for the wheel and a held settings step): a
         --  durable write per repeat held the window.
         begin
            Apply_Icon_Zoom
              (Model, Settings, Settings_Path,
               Steps    => (case Key is
                               when Guikit.Input.Key_Equal => 1,
                               when Guikit.Input.Key_Minus => -1,
                               when others                 => 0),
               Save_Now => not Repeated,
               Result   => Result,
               Reset    => Key = Guikit.Input.Key_0);
            --  Drop any parallel '=' / '-' / '0' character event so a zoomed
            --  keystroke never leaks a glyph into a focused text field.
            Result.Clear_Pending_Text := True;
         end;
         Files.Controller.Note_Key_Repeat (Model, False);
         Finish_Dispatch (Model, Settings, Settings_Path, Result);
         return;
      end if;

      declare
         Before    : constant Files.Settings.Settings_Model := Settings;
         Before_UI : constant UI_State := UI_State_Of (Model);
         Ran       : Boolean;
         Outcome : constant Files.Controller.Controller_Result :=
           Files.Controller.Handle_Key
             (Model          => Model,
              Settings       => Settings,
              Key            => Laid_Out_Key,
              Action         => Files.Events.Translate_Key (Laid_Out_Key, Modifiers),
              Modifiers      => Modifiers,
              Tree_Page_Rows => Tree_Page_Rows);
      begin
         case Outcome.Activation is
            --  Enter on an overlay's highlighted control: completed by the
            --  routine a click on that control runs, so both report the
            --  settings change, and run a menu row's command, the same way.
            when Files.Controller.Choose_Label =>
               Apply_Label (Model, Settings, Settings_Path, Outcome.Label, Result);
            when Files.Controller.Run_Menu_Row =>
               Apply_Context_Menu_Command (Model, Settings, Settings_Path, Outcome.Command, Modifiers, Result);
            when Files.Controller.No_Activation =>
               --  A view / info-pane change from the keyboard (Ctrl+1..4) has
               --  already run inside Handle_Key; Conclude writes it back, and
               --  applies a settings shortcut (or Enter in the palette).
               Conclude (Model, Settings, Settings_Path, Outcome, Before, Before_UI, Result, Ran);
               --  A settings shortcut (or Enter in the palette) ran; the
               --  shell drops any parallel character event.
               Result.Clear_Pending_Text := Ran;
         end case;
      end;

      --  Space is a reserved grid shortcut (Quick Look), not a type-ahead
      --  character: when the grid owns the keyboard, drop the parallel space
      --  character event so it never leaks into type-ahead. A space typed into a
      --  focused text field keeps its character event and types a space; one
      --  that flipped a settings toggle or choice, or opened a dropdown, is dropped like the grid's.
      if Key = Guikit.Input.Key_Space
        and then (Files.Model.Focus (Model) = Files.UI_Types.Focus_None
                  or else (Files.Model.Focus (Model) = Files.UI_Types.Focus_Settings_Input
                           and then Files.Model.Settings_Pane.Focused_Kind (Model) in
                             Guikit.Settings_Panel.Toggle | Guikit.Settings_Panel.Choice
                             | Guikit.Settings_Panel.Dropdown)
                  or else Pressed_Control)
      then
         Result.Clear_Pending_Text := True;
      end if;

      --  A reserved zoom chord is consumed even when a modal overlay blocks
      --  the zoom itself, so its parallel character event cannot type "=" into
      --  an overlay text field.
      if Zoom_Chord then
         Result.Clear_Pending_Text := True;
      end if;

      Files.Controller.Note_Key_Repeat (Model, False);
      Finish_Dispatch (Model, Settings, Settings_Path, Result);
   end Handle_Key;
