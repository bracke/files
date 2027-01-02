with Files.Commands.Context_Menus;
with Files.Rendering.Layouts.Menus;
separate (Files.Rendering.Build_Frame_Commands.Draw_Overlay_Commands)
   --  The context menu.
   procedure Draw_Context_Menu is
      use Files.Rendering.Layouts.Menus;
      use type Files.Commands.Context_Menus.Context_Menu_Row_Kind;
      Menu : constant Context_Menu_Layout :=
        Calculate_Context_Menu_Layout (Snapshot, Width, Height, Line_Height);
      --  Fit a menu label to its padded interior exactly as
      --  Add_Overlay_Text (Fit => True) fits overlay text, so a row's
      --  label is cut where any other fitted overlay text would be.
      Cell_W : constant Positive := Guikit.Layout.Caret_Advance_Width (Line_Height);

      function Own_Place (Command : Files.Commands.Own_Command_Id) return Positive is
        (Files.Commands.Command_Id'Pos (Command)
         - Files.Commands.Command_Id'Pos (Files.Commands.Own_Command_Id'First) + 1);

      --  A command's name; one of the user's own, the name they gave it.
      function Row_Label (Command : Files.Commands.Command_Id) return UString is
        (if Command in Files.Commands.Own_Command_Id
           and then Own_Place (Command) <= Snapshot.Own_Commands.Last_Index
         then Snapshot.Own_Commands (Own_Place (Command))
         else Command_Label (Command));

      --  A row at Row_X, Row_Y, Row_W, drawn as every menu row is
      --  (Guikit.Widgets.Draw_Menu_Row): a separator as a thin divider
      --  centred in its row, inset by the menu's padding, so the command
      --  groups above and below read as distinct; a command as its
      --  highlight, its fitted label (dimmed when disabled) and its
      --  accessibility node.
      procedure Draw_Row (Row : Positive; Row_X, Row_Y, Row_W : Natural) is
         Is_Separator : constant Boolean :=
           Menu.Rows (Row).Kind = Files.Commands.Context_Menus.Menu_Separator;
         Command : constant Files.Commands.Command_Id :=
           Menu.Rows (Row).Command;
         Enabled : constant Boolean :=
           not Is_Separator
           and then Command /= Files.Commands.No_Command
           and then Snapshot.Command_Enabled (Command);
         Line_Inset : constant Natural := Menu.Padding;
         Hovered : constant Boolean :=
           Is_Hovered (Row_X, Row_Y, Row_W, Menu.Row_Height);
         Pressed : constant Boolean :=
           Is_Pressed
             (Row_X, Row_Y, Row_W, Menu.Row_Height);
         Text_X  : constant Natural :=
           Row_X + Files.Rendering.Layouts.Field_Padding (Line_Height);
         Inner_W : constant Natural :=
           (if Row_W > 2 * Files.Rendering.Layouts.Field_Padding (Line_Height)
            then Row_W - 2 * Files.Rendering.Layouts.Field_Padding (Line_Height)
            else 0);
         --  The command's shortcut, at the row's far side when the row has
         --  room for it and two cells of its label.
         Keys    : constant String :=
           (if Is_Separator then ""
            else Files.Commands.Shortcut_Display_Text (Files.Commands.Shortcut_For (Command)));
         Keys_W  : constant Natural :=
           (if Guikit.Utf8.Display_Units (Keys) * Cell_W + 4 * Cell_W <= Inner_W
            then Guikit.Utf8.Display_Units (Keys) * Cell_W
            else 0);
         Label_W : constant Natural := (if Keys_W > 0 then Inner_W - Keys_W - 2 * Cell_W else Inner_W);
         Draw_W  : constant Natural :=
           Clipped_Size (Text_X, Label_W, Layout.Width);
         Capacity : constant Natural := Draw_W / Cell_W;
         Raw_Label : constant UString :=
           (if Is_Separator then Null_Unbounded_String else Row_Label (Command));
         Fitted    : constant UString :=
           Fitted_Text_For (Raw_Label, Capacity);
         --  Highlight fires on the keyboard-highlighted row (arrow
         --  navigation), so a keyboard user sees which command Enter will
         --  run, and under the pointer on a row that can run: a disabled
         --  row shows no hover or press, in every menu.
         Highlight : constant Boolean :=
           Row = Snapshot.Context_Menu_Highlight
           or else (Enabled and then (Pressed or else Hovered));
      begin
         Guikit.Widgets.Draw_Menu_Row
           (Rectangles      => Result.Overlay_Rectangles,
            Text            => Result.Overlay_Text,
            Clip_Width      => Layout.Width,
            Clip_Height     => Layout.Height,
            Row_X           => Row_X,
            Row_Y           => Row_Y,
            Row_Width       => Row_W,
            Row_Height      => Menu.Row_Height,
            Is_Separator    => Is_Separator,
            Separator_X     => Row_X + Line_Inset,
            Separator_Y     => Row_Y + Menu.Separator_Height / 2,
            Separator_Width => (if Row_W > 2 * Line_Inset then Row_W - 2 * Line_Inset else Row_W),
            Highlight       => Highlight,
            Pressed         => Pressed,
            Enabled         => Enabled,
            Label_X         => Text_X,
            Label_Y         => Row_Y + Centered (Menu.Row_Height, Line_Height),
            Label_Width     => Label_W,
            Label_Height    => Line_Height,
            Label_Text      => Fitted,
            Label_Truncated =>
              To_String (Fitted) /= To_String (Raw_Label),
            Shortcut_X      => Text_X + Inner_W - Keys_W,
            Shortcut_Width  => Keys_W,
            Shortcut_Text   => To_Unbounded_String ((if Keys_W > 0 then Keys else "")));
         if not Is_Separator then
            Add_Accessibility_Node
              (Role_Button,
               Row_X, Row_Y, Row_W, Menu.Row_Height,
               Row_Label (Command),
               Localized (Files.Commands.Description_Key (Command)),
               Enabled => Enabled);
         end if;
      end Draw_Row;
   begin
      if not Menu.Visible then
         return;
      end if;
      --  The shell consumes the next click to choose or dismiss this
      --  menu, so publish only its active choices to screen readers.
      Draw_Modal_Chrome
        (Menu.X, Menu.Y, Menu.Width, Menu.Height, Role_List, Localized ("accessibility.context_menu"));

      for Row in 1 .. Menu.Row_Count loop
         declare
            Row_X : constant Natural := Context_Menu_Row_Left (Menu, Row);
            Row_Y : constant Natural := Context_Menu_Row_Top (Menu, Row);
            Row_W : constant Natural := Context_Menu_Row_Width (Menu, Row);
         begin
            Draw_Row (Row, Row_X, Row_Y, Row_W);
         end;
      end loop;

      if Menu.Column_Count > 1 and then Menu.Column_Width > 0 then
         Add_Overlay_Rect
           (Guikit.Layout.Saturating_Add (Menu.X, Menu.Column_Width),
            Menu.Y,
            1,
            Menu.Height,
            Border_Color);
      end if;
   end Draw_Context_Menu;
