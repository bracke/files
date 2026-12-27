separate (Files.Rendering.Layouts.Dialogs)
   function Calculate_Conflict_Dialog_Layout
     (Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Conflict_Dialog_Layout
   is
      Pad      : constant Natural := Dialog_Padding (Line_Height);
      Replace_W : constant Natural := Text_Button_Width ("dialog.paste_conflict.button.replace", Line_Height);
      Skip_W    : constant Natural := Text_Button_Width ("dialog.paste_conflict.button.skip", Line_Height);
      Rename_W  : constant Natural := Text_Button_Width ("dialog.paste_conflict.button.rename", Line_Height);
      Cancel_W  : constant Natural := Text_Button_Width ("dialog.paste_conflict.button.cancel", Line_Height);
      Labels_W  : constant Natural :=
        Guikit.Layout.Saturating_Add
          (Guikit.Layout.Saturating_Add (Replace_W, Skip_W), Guikit.Layout.Saturating_Add (Rename_W, Cancel_W));
      Row_W     : constant Natural :=
        Guikit.Layout.Saturating_Add (Labels_W, Guikit.Layout.Saturating_Multiply (Pad, 5));
      --  As wide as every dialog, and wider where its buttons need it.
      Width    : constant Natural :=
        Natural'Max (Dialog_Box_Width (Layout, Line_Height), Natural'Min (Layout.Width, Row_W));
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
      --  The buttons stand at the right end, as wide as their labels; a
      --  window too narrow for them has them share its width.
      Fits       : constant Boolean := Row_W <= Width;
      Button_Gap : constant Natural :=
        (if Fits then Pad elsif Width > 4 then Natural'Min (Pad, (Width - 4) / 5) else 0);
      Shared_W   : constant Natural :=
        (Width - Guikit.Layout.Saturating_Multiply (Button_Gap, 5)) / 4;

      function Shown (Wanted : Natural) return Natural is (if Fits then Wanted else Shared_W);
      function After (Left, Button_W : Natural) return Natural is
        (Guikit.Layout.Saturating_Add (Left, Guikit.Layout.Saturating_Add (Shown (Button_W), Button_Gap)));

      Replace_X  : constant Natural :=
        Guikit.Layout.Saturating_Add (X, (if Fits then Width - Row_W + Button_Gap else Button_Gap));
      Skip_X     : constant Natural := After (Replace_X, Replace_W);
      Rename_X   : constant Natural := After (Skip_X, Skip_W);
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
         Replace_X     => Replace_X,
         Skip_X        => Skip_X,
         Rename_X      => Rename_X,
         Cancel_X      => After (Rename_X, Rename_W),
         Replace_Width => Shown (Replace_W),
         Skip_Width    => Shown (Skip_W),
         Rename_Width  => Shown (Rename_W),
         Cancel_Width  => Shown (Cancel_W),
         Close_Button  => Panel_Close_Button (X, Bands.Y, Width, Bands.Height, Line_Height));
   end Calculate_Conflict_Dialog_Layout;
