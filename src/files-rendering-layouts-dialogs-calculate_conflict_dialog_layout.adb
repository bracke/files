separate (Files.Rendering.Layouts.Dialogs)
   function Calculate_Conflict_Dialog_Layout
     (Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Conflict_Dialog_Layout
   is
      Pad      : constant Natural := Dialog_Padding (Line_Height);
      Width    : constant Natural := Dialog_Box_Width (Layout, Line_Height);
      X        : constant Natural := Centered (Layout.Width, Width);
      --  Message, the apply-to-all row and the buttons, four gaps of room.
      Bands    : constant Band_Stack :=
        Stack_Bands
          (Layout, Line_Height,
           Desired_Middle_H  => Line_Height,
           Gaps              => 4,
           Middle_Share      => 2,
           Gaps_Below_Middle => 1);
      Side_Pad : constant Natural := Natural'Min (Pad, Width / 2);
      Apply_W  : constant Natural := Width - Guikit.Layout.Saturating_Multiply (Side_Pad, 2);
      Button_Gap : constant Natural :=
        (if Width > 4 then Natural'Min (Pad, (Width - 4) / 5) else 0);
      Inner_Buttons : constant Natural :=
        Width - Guikit.Layout.Saturating_Multiply (Button_Gap, 5);
      Button_W   : constant Natural := Inner_Buttons / 4;
      Button_Step : constant Natural := Guikit.Layout.Saturating_Add (Button_W, Button_Gap);
   begin
      return
        (X             => X,
         Y             => Bands.Y,
         Width         => Width,
         Height        => Bands.Height,
         Message_X      => Guikit.Layout.Saturating_Add (X, Side_Pad),
         Message_Y      => Bands.Message_Y,
         Message_Width  => Apply_W,
         Message_Height => Bands.Message_H,
         Apply_X       => Guikit.Layout.Saturating_Add (X, Side_Pad),
         Apply_Y       => Bands.Middle_Y,
         Apply_Width   => Apply_W,
         Apply_Height  => Bands.Middle_H,
         Button_Y      => Bands.Button_Y,
         Button_Height => Bands.Button_H,
         Replace_X     => Guikit.Layout.Saturating_Add (X, Button_Gap),
         Skip_X        => Guikit.Layout.Saturating_Add (X, Guikit.Layout.Saturating_Add (Button_Gap, Button_Step)),
         Rename_X      =>
           Guikit.Layout.Saturating_Add
             (X, Guikit.Layout.Saturating_Add (Button_Gap, Guikit.Layout.Saturating_Multiply (Button_Step, 2))),
         Cancel_X      =>
           Guikit.Layout.Saturating_Add
             (X, Guikit.Layout.Saturating_Add (Button_Gap, Guikit.Layout.Saturating_Multiply (Button_Step, 3))),
         Button_Width  => Button_W,
         Close_Button  => Panel_Close_Button (X, Bands.Y, Width, Bands.Height, Line_Height));
   end Calculate_Conflict_Dialog_Layout;
