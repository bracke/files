with Files.UI_Types;
with Guikit.Text_Fields;
separate (Files.Rendering.Build_Frame_Commands.Draw_Toolbar)
   --  The filter field.
   procedure Draw_Filter_Field is
      Text_Region : constant Field_Text_Region := Filter_Field_Text_Region (Toolbar, Line_Height);
      --  The box, as the click zone hit-tests it.
      Filter_X    : constant Natural := Text_Region.Field_X;
      Filter_W    : constant Natural := Text_Region.Field_Width;
      Focused     : constant Boolean := Snapshot.Focus = Files.UI_Types.Focus_Filter_Input;
   begin
      declare
         Filter_Text_W : constant Natural := Text_Region.Width;
         Filter_Raw    : constant String := To_String (Snapshot.Filter_Text);
         --  While focused, start the text far enough in that the caret shows.
         View          : constant Guikit.Text_Fields.View :=
           (if Focused
            then Field_View (Filter_Raw, Snapshot.Text_Cursor_Position, Filter_Text_W, Line_Height)
            else (others => <>));
         Filter_Shown  : constant UString :=
           To_Unbounded_String (Filter_Raw (Filter_Raw'First + View.Skip_Bytes .. Filter_Raw'Last));
      begin
         Add_Input_Field
           (Filter_X,
            Toolbar_Input_Y,
            Filter_W,
            Toolbar_Input_H);
         if Focused then
            Draw_Selected (Text_Region, Filter_Raw, View);
         end if;
         Add_Text
           (Text_Region.X,
            Toolbar_Input_Text_Y,
            Filter_Text_W,
            Toolbar_Input_Text_H,
            (if Length (Snapshot.Filter_Text) = 0
             then To_Unbounded_String (Files.Localization.Text ("filter.placeholder"))
             else Filter_Shown),
            (if Length (Snapshot.Filter_Text) = 0 then Muted_Text_Color
             elsif Snapshot.Filter_Finds_Nothing then Error_Text_Color
             else Text_Color),
            --  Unfitted under a bidi cut, as the path field's text.
            Fit         => Length (Snapshot.Filter_Text) = 0 or else View.Cut_Columns = Guikit.Draw.Auto_Cut,
            Cut_Columns => (if Length (Snapshot.Filter_Text) = 0 then Guikit.Draw.Auto_Cut else View.Cut_Columns));
         Draw_Field_State (Text_Region, Focused, Valid => True, Caret_X => View.Caret_X);
         Add_Command_Tooltip
           (Filter_X, Toolbar_Input_Y, Filter_W, Toolbar_Input_H, Files.Commands.Focus_Filter_Input_Command);
      end;
      --  The field's own box, not its whole toolbar section: a screen
      --  reader's request on it is answered by focusing the field
      --  (Files.Events.Translate_Field_Request matches exactly this box).
      Add_Accessibility_Node
        (Role_Text_Input,
         Filter_X,
         Toolbar_Input_Y,
         Filter_W,
         Toolbar_Input_H,
         Localized (Files.Commands.Name_Key (Files.Commands.Focus_Filter_Input_Command)),
         Snapshot.Filter_Text,
         Enabled => True,
         Focused => Focused);

   end Draw_Filter_Field;
