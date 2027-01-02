separate (Files.Rendering.Layouts.Dialogs)
   function Calculate_Paste_Progress_Layout
     (Layout      : Layout_Metrics;
      Line_Height : Positive;
      Amounts     : Boolean := False)
      return Paste_Progress_Layout
   is
      Pad       : constant Natural := Dialog_Padding (Line_Height);
      Width     : constant Natural := Dialog_Box_Width (Layout, Line_Height);
      X         : constant Natural := Centered (Layout.Width, Width);
      --  Message, the bar and Cancel, five gaps of room: two between the
      --  bar and Cancel.
      Bands     : constant Band_Stack :=
        Stack_Bands
          (Layout, Line_Height,
           Desired_Middle_H  => Natural'Max (Guikit.Layout.Scaled (6, Line_Height), Line_Height / 2),
           Gaps              => 5,
           Middle_Share      => 3,
           Gaps_Below_Middle => 2,
           Message_Lines     => (if Amounts then 3 else 2));
      Side_Pad  : constant Natural := Natural'Min (Pad, Width / 2);
      Bar_W     : constant Natural := Width - Guikit.Layout.Saturating_Multiply (Side_Pad, 2);
      Button_W  : constant Natural :=
        Natural'Min
          (Text_Button_Width ("dialog.paste_progress.button.cancel", Line_Height),
           Bar_W);
      Button_X  : constant Natural :=
        Guikit.Layout.Saturating_Add
          (Guikit.Layout.Saturating_Add (X, Side_Pad), Bar_W - Button_W);
      --  As wide as the wider of its two labels, where there is room left.
      Pause_W   : constant Natural :=
        Natural'Min
          (Natural'Max
             (Text_Button_Width ("dialog.paste_progress.button.pause", Line_Height),
              Text_Button_Width ("dialog.paste_progress.button.resume", Line_Height)),
           Bar_W - Natural'Min (Bar_W, Button_W + Side_Pad));
   begin
      return
        (X             => X,
         Y             => Bands.Y,
         Width         => Width,
         Height        => Bands.Height,
         Message_X      => Guikit.Layout.Saturating_Add (X, Side_Pad),
         Message_Y      => Bands.Message_Y,
         Message_Width  => Bar_W,
         Message_Height => Bands.Message_H,
         Bar_X         => Guikit.Layout.Saturating_Add (X, Side_Pad),
         Bar_Y         => Bands.Middle_Y,
         Bar_Width     => Bar_W,
         Bar_Height    => Bands.Middle_H,
         Cancel_X      => Button_X,
         Cancel_Y      => Bands.Button_Y,
         Cancel_Width  => Button_W,
         Cancel_Height => Bands.Button_H,
         Pause_X       => Button_X - Natural'Min (Button_X - X, Pause_W + Side_Pad),
         Pause_Width   => Pause_W);
   end Calculate_Paste_Progress_Layout;
