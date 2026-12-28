separate (Files.Rendering.Build_Frame_Commands)
   procedure Draw_Toolbar_Button
     (Command      : Files.Commands.Registered_Command_Id;
      X, Y         : Natural;
      Button_W     : Natural;
      Button_H     : Natural;
      Group_Before : Boolean := False;
      Group_After  : Boolean := False;
      Enabled      : Boolean := True;
      On           : Boolean := False;
      Live         : Boolean := False;
      Overlay      : Boolean := False)
   is
      --  Per-button visual padding (Geometry's Toolbar_* constants).
      Pad_V     : constant Natural :=
        Natural'Min
          (Guikit.Layout.Scaled (Toolbar_Button_Inset_V, Line_Height), Button_H / Toolbar_Button_Inset_V_Fraction);
      Inner_Pad : constant Natural :=
        Natural'Min
          (Guikit.Layout.Scaled (Toolbar_Button_Inner_Pad, Line_Height),
           Button_W / Toolbar_Button_Inner_Pad_Fraction);
      Group_Pad : constant Natural :=
        Natural'Min (Guikit.Layout.Scaled (Toolbar_Group_Pad, Line_Height), Button_W / Toolbar_Group_Pad_Fraction);
      Pad_L     : constant Natural := (if Group_Before then Group_Pad else Inner_Pad);
      Pad_R     : constant Natural := (if Group_After then Group_Pad else Inner_Pad);
      Visible_X : constant Natural := Guikit.Layout.Saturating_Add (X, Pad_L);
      Visible_W : constant Natural :=
        (if Button_W > Guikit.Layout.Saturating_Add (Pad_L, Pad_R) then Button_W - Pad_L - Pad_R else 0);
      --  The box goes down with its icon, never past the button.
      Drop      : constant Natural := Natural'Min (Guikit.Layout.Scaled (Toolbar_Icon_Drop, Line_Height), Pad_V);
      Visible_Y : constant Natural := Guikit.Layout.Saturating_Add (Y, Guikit.Layout.Saturating_Add (Pad_V, Drop));
      Visible_H : constant Natural :=
        (if Button_H > Guikit.Layout.Saturating_Multiply (Pad_V, 2)
         then Button_H - Guikit.Layout.Saturating_Multiply (Pad_V, 2)
         else 0);
      --  The icon's margins inside a full-width button scale with it.
      Full_W    : constant Natural := Toolbar.Button_Width;
      Icon_Size : constant Natural :=
        (if Visible_W >= Full_W - Guikit.Layout.Scaled (Toolbar_Full_Button_Slack, Line_Height)
         then Natural'Min (Visible_H, Full_W - Guikit.Layout.Scaled (Toolbar_Icon_Margin, Line_Height))
         else Natural'Min (Visible_W, Visible_H));
      Icon_X    : constant Natural := Visible_X + (Visible_W - Icon_Size) / 2;
      Icon_Y    : constant Natural := Visible_Y + (Visible_H - Icon_Size) / 2;
      Hovered   : constant Boolean :=
        (Has_Hover or else (Live and then Pointer.Has_Hover))
        and then Contains_Point (X, Y, Button_W, Button_H, Hover_X, Hover_Y);
      Pressed   : constant Boolean := Is_Pressed (X, Y, Button_W, Button_H, Live);

      --  The button's box, filled and bordered.
      procedure Draw_Box (Color : Render_Color) is
      begin
         if Overlay then
            Add_Overlay_Rect (Visible_X, Visible_Y, Visible_W, Visible_H, Color);
            Add_Overlay_Border (Visible_X, Visible_Y, Visible_W, Visible_H, Border_Color);
         else
            Add_Rect (Visible_X, Visible_Y, Visible_W, Visible_H, Color);
            Add_Border (Visible_X, Visible_Y, Visible_W, Visible_H, Border_Color);
         end if;
      end Draw_Box;
   begin
      if Button_W = 0 or else Button_H = 0 then
         return;
      end if;
      if Visible_W > 0 and then Visible_H > 0 then
         --  Idle and disabled buttons have no fill and no border; only the
         --  icon dims when disabled.
         if Pressed then
            Draw_Box (Pressed_Color);
         elsif On then
            Draw_Box (Selection_Color);
         elsif Hovered then
            Draw_Box (Hover_Color);
         end if;
      end if;
      if Command = Files.Commands.Select_Drive_Command then
         Add_Toolbar_Drive_Icon (Icon_X, Icon_Y, Icon_Size, Enabled);
      else
         Add_Toolbar_Asset_Icon (Command, Icon_X, Icon_Y, Icon_Size, Enabled, Overlay);
      end if;
      Add_Command_Tooltip (X, Y, Button_W, Button_H, Command);
      Add_Accessibility_Node
        (Role_Button, X, Y, Button_W, Button_H,
         Command_Label (Command),
         Localized (Files.Commands.Description_Key (Command)),
         Enabled  => Enabled,
         Selected => On);
   end Draw_Toolbar_Button;
