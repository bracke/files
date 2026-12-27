separate (Files.Rendering.Build_Frame_Commands)
   procedure Add_Scrollbar
     (Track_X  : Natural;
      Track_Y  : Natural;
      Track_W  : Natural;
      Track_H  : Natural;
      Thumb_Y  : Natural;
      Thumb_H  : Natural) is
   begin
      Guikit.Widgets.Draw_Scrollbar
        (Rectangles   => Result.Rectangles,
         Clip_Width   => Layout.Width,
         Clip_Height  => Layout.Height,
         Track_X      => Track_X,
         Track_Y      => Track_Y,
         Track_Length => Track_H,
         Thumb        => (Length => Thumb_H, Offset => Thumb_Y - Track_Y),
         Line_Height  => Line_Height,
         Room         => Track_W);
   end Add_Scrollbar;
