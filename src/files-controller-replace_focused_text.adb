separate (Files.Controller)
   procedure Replace_Focused_Text
     (Model : in out Files.Model.Window_Model;
      Text  : String) is
   begin
      case Files.Model.Focus (Model) is
         when Files.UI_Types.Focus_Path_Input =>
            Files.Model.Set_Path_Input_Text (Model, Text);
         when Files.UI_Types.Focus_Filter_Input =>
            Files.Model.Filtering.Set_Filter (Model, Text);
         when Files.UI_Types.Focus_Rename_Input =>
            Files.Model.Rename.Set_Text (Model, Text);
         when Files.UI_Types.Focus_Command_Palette =>
            Files.Model.Command_Palette.Set_Query (Model, Text);
            --  The query's matches are there before the next frame: a key
            --  queued behind the typing (Enter) acts on them.
            Files.Overlays.Command_Palette.Ensure_Listed (Model);
         when Files.UI_Types.Focus_Settings_Input =>
            Files.Model.Settings_Pane.Set_Focused_Value (Model, Text);
            declare
               Saved : constant Boolean :=
                 Files.Overlays.Settings_Form.Apply_Change (Model, Files.Model.Settings_Pane.Take_Change (Model));
               pragma Unreferenced (Saved);
            begin
               null;  --  a text edit updates the draft; Enter saves it (Commit_Focused_Text)
            end;
         when Files.UI_Types.Focus_Regexp_Helper =>
            Files.Model.Regexp_Helper.Set_Text (Model, Text);
            declare
               What : constant Files.Overlays.Regexp_Helper.Outcome :=
                 Files.Overlays.Regexp_Helper.Apply_Change (Model);
               pragma Unreferenced (What);
            begin
               null;  --  a typed text only goes on
            end;
         when Files.UI_Types.Focus_Ownership_Input =>
            Files.Model.Ownership_Input.Set_Ownership_Input_Text (Model, Text);
         when Files.UI_Types.Focus_Preview_Search =>
            Files.Model.Quick_Look.Set_Search_Text (Model, Text);
         when Files.UI_Types.Focus_None =>
            null;
      end case;
   end Replace_Focused_Text;
