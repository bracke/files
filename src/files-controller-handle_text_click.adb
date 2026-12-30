separate (Files.Controller)
   function Handle_Text_Click
     (Model           : in out Files.Model.Window_Model;
      Target          : Files.UI_Types.Focus_Target;
      Cursor_Position : Natural;
      Item_Index      : Natural := 0;
      Extend          : Boolean := False;
      Word            : Boolean := False)
      return Controller_Result
   is
      Old_Focus  : constant Files.UI_Types.Focus_Target := Files.Model.Focus (Model);
      Old_Cursor : constant Natural := Files.Model.Text_Cursor_Position (Model);
      Top        : Files.Model.Input_Overlay;
      From, To   : Natural;
      use type Files.UI_Types.Input_Overlay;
   begin
      if Target = Files.UI_Types.Focus_Command_Palette
        and then not Files.Model.Command_Palette.Is_Open (Model)
      then
         return Make_Result (Controller_Ignored);
      elsif Target = Files.UI_Types.Focus_Settings_Input
        and then not Files.Model.Settings_Pane.Is_Open (Model)
      then
         return Make_Result (Controller_Ignored);
      elsif Target = Files.UI_Types.Focus_Regexp_Helper
        and then not Files.Model.Regexp_Helper.In_Text (Model)
      then
         return Make_Result (Controller_Ignored);
      elsif Target = Files.UI_Types.Focus_Rename_Input
        and then not Files.Model.Rename.Is_Active (Model)
      then
         return Make_Result (Controller_Ignored);
      end if;

      --  The overlay on top (Files.UI_Types.Overlay_Stack) takes the click: only
      --  the palette's, the pane's and a preview's own fields are text it owns.
      if Files.Model.Topmost_Overlay (Model, Top)
        and then not (Top = Files.UI_Types.Command_Palette_Overlay
                      and then Target = Files.UI_Types.Focus_Command_Palette)
        and then not (Top = Files.UI_Types.Settings_Pane_Overlay and then Target = Files.UI_Types.Focus_Settings_Input)
        and then not (Top = Files.UI_Types.Regexp_Helper_Overlay and then Target = Files.UI_Types.Focus_Regexp_Helper)
        and then not (Top = Files.UI_Types.Quick_Look_Overlay
                      and then Target = Files.UI_Types.Focus_Preview_Search
                      and then Files.Model.Quick_Look.Is_Searchable (Model))
      then
         return Make_Result (Controller_Ignored);
      end if;

      case Target is
         when Files.UI_Types.Focus_Path_Input =>
            if Files.Model.Focus (Model) /= Files.UI_Types.Focus_Path_Input then
               Files.Model.Focus_Path_Input (Model);
            end if;
         when Files.UI_Types.Focus_Filter_Input =>
            if Files.Model.Focus (Model) /= Files.UI_Types.Focus_Filter_Input then
               Files.Model.Focus_Filter_Input (Model);
            end if;
         when Files.UI_Types.Focus_Rename_Input =>
            Files.Model.Focus_Rename_Input (Model);
         when Files.UI_Types.Focus_Command_Palette =>
            Files.Model.Command_Palette.Focus_Input (Model);
         when Files.UI_Types.Focus_Settings_Input =>
            --  Handle_Settings_Click focuses a text (the panel hit-tests it);
            --  this only moves and selects in the one focused.
            if Old_Focus /= Files.UI_Types.Focus_Settings_Input then
               return Make_Result (Controller_Ignored);
            end if;
         when Files.UI_Types.Focus_Regexp_Helper =>
            --  Its form focuses a field; this moves in the one focused.
            null;
         when Files.UI_Types.Focus_Ownership_Input =>
            --  The ownership editor is opened through its own click action; a
            --  text click only moves in the one open.
            if Old_Focus /= Files.UI_Types.Focus_Ownership_Input then
               return Make_Result (Controller_Ignored);
            end if;
         when Files.UI_Types.Focus_Preview_Search =>
            Files.Model.Quick_Look.Focus_Search (Model);
         when Files.UI_Types.Focus_None =>
            return Make_Result (Controller_Ignored);
      end case;

      --  A rename click moves only the clicked field's caret, keeping the
      --  other synchronized carets in place.
      if Target = Files.UI_Types.Focus_Rename_Input then
         if Word then
            Files.Model.Rename.Select_Word (Model, Item_Index, Cursor_Position);
         else
            Files.Model.Rename.Set_Caret
              (Model, Item_Index, Cursor_Position, Extend => Extend and then Old_Focus = Target);
         end if;
         return Make_Result (Controller_Text_Updated);
      end if;

      if Files.Model.Field_Selection.Is_Offered (Model) and then (Word or else (Extend and then Old_Focus = Target))
      then
         if Word then
            Files.Model.Field_Selection.Select_Word (Model, Cursor_Position);
         else
            Files.Model.Field_Selection.Extend_To (Model, Cursor_Position);
         end if;
         return Make_Result (Controller_Text_Updated);
      end if;

      Files.Model.Field_Selection.Selected_Range (Model, From, To);
      Files.Model.Set_Text_Cursor_Position (Model, Cursor_Position);
      return
        Changed_Result
          (Files.Model.Focus (Model) = Old_Focus
             and then From = To
             and then Files.Model.Text_Cursor_Position (Model) = Old_Cursor,
           Controller_Text_Updated);
   end Handle_Text_Click;
