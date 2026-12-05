separate (Files.Rendering.Geometry)
   function Calculate_Drag_Preview_Placement
     (Frame_Width, Frame_Height, Pointer_X, Pointer_Y : Natural;
      Line_Height                                     : Positive)
      return Drag_Preview_Placement
   is
      Width  : Natural renames Frame_Width;
      Height : Natural renames Frame_Height;
      --  The preview's chrome at the reference line height, scaled with
      --  the text it is drawn beside.
      Small_Pad    : constant Natural := Guikit.Layout.Scaled (8, Line_Height);
      Large_Pad    : constant Natural := Guikit.Layout.Scaled (16, Line_Height);
      Desired_Icon : constant Natural :=
        Natural'Min
          (Natural'Max (Line_Height, Guikit.Layout.Scaled (28, Line_Height)),
           Guikit.Layout.Scaled (48, Line_Height));
      Desired_H : constant Natural :=
        Guikit.Layout.Saturating_Add (Desired_Icon, Large_Pad);
      Panel_H   : constant Natural := Natural'Min (Desired_H, Height);
      Panel_W   : constant Natural :=
        Natural'Min
          (Natural'Max
             (Guikit.Layout.Saturating_Add
                (Guikit.Layout.Saturating_Add (Desired_Icon, Small_Pad),
                 Guikit.Layout.Saturating_Multiply (Line_Height, 8)),
              Guikit.Layout.Saturating_Add (Desired_Icon, Large_Pad)),
           Natural'Max (1, Width));
      Offset    : constant Natural := Guikit.Layout.Scaled (14, Line_Height);
      Panel_X   : constant Natural :=
        (if Pointer_X <= Natural'Last - Offset
           and then Pointer_X + Offset <= Width
           and then Width > Panel_W
         then Natural'Min (Pointer_X + Offset, Width - Panel_W)
         elsif Width > Panel_W
         then Width - Panel_W
         else 0);
      Panel_Y   : constant Natural :=
        (if Pointer_Y <= Natural'Last - Offset
           and then Pointer_Y + Offset <= Height
           and then Height > Panel_H
         then Natural'Min (Pointer_Y + Offset, Height - Panel_H)
         elsif Height > Panel_H
         then Height - Panel_H
         else 0);
      Pad       : constant Natural :=
        Natural'Min (Small_Pad, Natural'Min (Panel_W / 4, Panel_H / 4));
      Inner_W   : constant Natural :=
        (if Panel_W > Guikit.Layout.Saturating_Multiply (Pad, 2)
         then Panel_W - Guikit.Layout.Saturating_Multiply (Pad, 2)
         else 0);
      Inner_H   : constant Natural :=
        (if Panel_H > Guikit.Layout.Saturating_Multiply (Pad, 2)
         then Panel_H - Guikit.Layout.Saturating_Multiply (Pad, 2)
         else 0);
      Fitted_Icon : constant Natural := Natural'Min (Desired_Icon, Inner_H);
      Icon_Size : constant Natural :=
        (if Inner_W > Guikit.Layout.Saturating_Add (Fitted_Icon,
          Guikit.Layout.Saturating_Multiply (Line_Height, 2))
         then Fitted_Icon
         else 0);
      Gap       : constant Natural :=
        (if Icon_Size > 0 then Natural'Min (Small_Pad, Inner_W - Icon_Size) else 0);
      Icon_X    : constant Natural := Guikit.Layout.Saturating_Add (Panel_X, Pad);
      Icon_Y    : constant Natural :=
        Guikit.Layout.Saturating_Add
          (Panel_Y,
           Guikit.Layout.Saturating_Add
             (Pad, Centered (Inner_H, Icon_Size)));
      Text_X    : constant Natural :=
        Guikit.Layout.Saturating_Add (Icon_X, Guikit.Layout.Saturating_Add (Icon_Size, Gap));
      Text_W    : constant Natural :=
        (if Inner_W > Guikit.Layout.Saturating_Add (Icon_Size, Gap)
         then Inner_W - Icon_Size - Gap
         else 0);
      Text_H    : constant Natural := Natural'Min (Line_Height, Inner_H);
      Text_Y    : constant Natural :=
        Guikit.Layout.Saturating_Add
          (Panel_Y, Guikit.Layout.Saturating_Add
             (Pad, Centered (Inner_H, Text_H)));
   begin
      return
        (Panel_X   => Panel_X,
         Panel_Y   => Panel_Y,
         Panel_W   => Panel_W,
         Panel_H   => Panel_H,
         Icon_X    => Icon_X,
         Icon_Y    => Icon_Y,
         Icon_Size => Icon_Size,
         Text_X    => Text_X,
         Text_Y    => Text_Y,
         Text_W    => Text_W,
         Text_H    => Text_H);
   end Calculate_Drag_Preview_Placement;
