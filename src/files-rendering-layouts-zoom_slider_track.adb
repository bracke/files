separate (Files.Rendering.Layouts)
   procedure Zoom_Slider_Track
     (Slider      : Zoom_Slider_Span;
      Line_Height : Positive;
      Track_X     : out Natural;
      Track_Width : out Natural)
   is
      Pad : constant Natural := Guikit.Layout.Scaled (12, Line_Height);
   begin
      Track_X := Guikit.Layout.Saturating_Add (Slider.X, Pad);
      Track_Width := (if Slider.Width > 2 * Pad then Slider.Width - 2 * Pad else 0);
   end Zoom_Slider_Track;
