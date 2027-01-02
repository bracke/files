with Files.Model.Support;
with Guikit.Utf8.Editing;

package body Files.Model.Field_Selection is

   use Ada.Strings.Unbounded;

   function Is_Offered (Model : Window_Model) return Boolean is
     (case Focus (Model) is
         when Files.UI_Types.Focus_Path_Input | Files.UI_Types.Focus_Filter_Input
            | Files.UI_Types.Focus_Ownership_Input | Files.UI_Types.Focus_Preview_Search
            | Files.UI_Types.Focus_Command_Palette => True,
         when Files.UI_Types.Focus_Regexp_Helper   => Guikit.Row_Form.In_Text (Model.Regexp_Helper.Form),
         when Files.UI_Types.Focus_Settings_Input  =>
           Guikit.Settings_Panel.Focused_Kind (Model.Settings_Panel_View) in Guikit.Settings_Panel.Text,
         when others                               => False);

   --  Change the focused field, which the window's chrome or its overlay
   --  draws. Nothing changes when no field these select in is focused.
   procedure Change
     (Model  : in out Window_Model;
      Update : not null access procedure (Field : in out Text_Field_State))
   is
      Field : Text_Field_State;
   begin
      if not Is_Offered (Model) then
         return;
      end if;
      if Model.Focus_Value in Files.UI_Types.Focus_Command_Palette | Files.UI_Types.Focus_Settings_Input
                             | Files.UI_Types.Focus_Regexp_Helper
      then
         Support.Touch_Overlay (Model);
      else
         Support.Touch_Header (Model);
      end if;
      case Model.Focus_Value is
         when Files.UI_Types.Focus_Path_Input =>
            Update (Model.Path_Input.Edit);
         when Files.UI_Types.Focus_Filter_Input =>
            Update (Model.Filter);
         when Files.UI_Types.Focus_Ownership_Input =>
            Update (Model.Ownership_Input.Edit);
         when Files.UI_Types.Focus_Preview_Search =>
            Update (Model.Quick_Look.Search.Edit);
         when Files.UI_Types.Focus_Command_Palette =>
            Field := Guikit.Command_Palette.Query_Field (Model.Command_Palette.View);
            Update (Field);
            Guikit.Command_Palette.Select_Query
              (Model.Command_Palette.View, Field.Cursor, (if Field.Selecting then Field.Anchor else Field.Cursor));
         when Files.UI_Types.Focus_Settings_Input =>
            Field := Guikit.Settings_Panel.Focused_Text_Field (Model.Settings_Panel_View);
            Update (Field);
            Guikit.Settings_Panel.Select_Focused_Text
              (Model.Settings_Panel_View, Field.Cursor, (if Field.Selecting then Field.Anchor else Field.Cursor));
         when Files.UI_Types.Focus_Regexp_Helper =>
            Field := Guikit.Row_Form.Focused_Text (Model.Regexp_Helper.Form);
            Update (Field);
            Guikit.Row_Form.Select_Text (Model.Regexp_Helper.Form, Field);
         when others =>
            null;
      end case;
   end Change;

   --  The focused field, the empty one when it is none of these.
   function Current (Model : Window_Model) return Text_Field_State is
     (case Model.Focus_Value is
         when Files.UI_Types.Focus_Path_Input      => Model.Path_Input.Edit,
         when Files.UI_Types.Focus_Filter_Input    => Model.Filter,
         when Files.UI_Types.Focus_Ownership_Input => Model.Ownership_Input.Edit,
         when Files.UI_Types.Focus_Preview_Search  => Model.Quick_Look.Search.Edit,
         when Files.UI_Types.Focus_Command_Palette =>
           Guikit.Command_Palette.Query_Field (Model.Command_Palette.View),
         when Files.UI_Types.Focus_Settings_Input  =>
           Guikit.Settings_Panel.Focused_Text_Field (Model.Settings_Panel_View),
         when Files.UI_Types.Focus_Regexp_Helper   => Guikit.Row_Form.Focused_Text (Model.Regexp_Helper.Form),
         when others                               => (others => <>));

   --  Where the last frame drew the overlay's focused field.
   function Drawn (Model : Window_Model) return Guikit.Text_Fields.Drawn_Field is
     (case Model.Focus_Value is
         when Files.UI_Types.Focus_Command_Palette =>
           (if Model.Command_Palette.Open then Guikit.Command_Palette.Drawn_Query (Model.Command_Palette.View)
            else (others => <>)),
         when Files.UI_Types.Focus_Settings_Input  =>
           Guikit.Settings_Panel.Drawn_Text (Model.Settings_Panel_View),
         when Files.UI_Types.Focus_Regexp_Helper   => Guikit.Row_Form.Drawn_Text (Model.Regexp_Helper.Form),
         when others                               => (others => <>));

   function Overlay_Text_Hit (Model : Window_Model; X, Y : Integer) return Boolean is
     (Guikit.Text_Fields.Contains (Drawn (Model), X, Y));

   function Overlay_Cursor_At (Model : Window_Model; X : Integer) return Natural is
     (Guikit.Text_Fields.Cursor_At (Drawn (Model), To_String (Current (Model).Text), X));

   procedure Selected_Range (Model : Window_Model; From, To : out Natural) is
   begin
      if Is_Offered (Model) then
         Guikit.Text_Fields.Selected_Range (Current (Model), From, To);
      else
         From := Text_Cursor_Position (Model);
         To := From;
      end if;
   end Selected_Range;

   function Selected_Text (Model : Window_Model) return String is
     --  A password typed is not handed out.
     (if Model.Command_Palette.Open and then Model.Command_Palette.Mode = Palette_Prompt
        and then Model.Command_Palette.Prompt in Prompt_Password | Prompt_New_Password
      then "" else Guikit.Text_Fields.Selected_Text (Current (Model)));

   procedure Extend_To (Model : in out Window_Model; Position : Natural) is
      procedure Extend (Field : in out Text_Field_State) is
      begin
         Guikit.Text_Fields.Place_Caret
           (Field, Guikit.Utf8.Editing.Boundary_At_Or_Before (To_String (Field.Text), Position), Extend => True);
      end Extend;
   begin
      Change (Model, Extend'Access);
   end Extend_To;

   procedure Select_Word (Model : in out Window_Model; Position : Natural) is
      procedure Choose (Field : in out Text_Field_State) is
      begin
         Guikit.Text_Fields.Choose_Word (Field, Position);
      end Choose;
   begin
      Change (Model, Choose'Access);
   end Select_Word;

   procedure Select_All (Model : in out Window_Model) is
   begin
      Change (Model, Guikit.Text_Fields.Choose_All'Access);
   end Select_All;

   procedure Deselect_All (Model : in out Window_Model) is
      procedure Clear (Field : in out Text_Field_State) is
      begin
         Field.Selecting := False;
      end Clear;
   begin
      Change (Model, Clear'Access);
   end Deselect_All;

end Files.Model.Field_Selection;
