separate (Files.Rendering.Layouts)
   function Main_Content_Rect (Layout : Layout_Metrics) return Content_Rectangle is
      Margin  : constant Natural := Main_Content_Padding (Layout);
      --  The scrollbar stands in the right margin, whether it shows or not:
      --  the items keep their places as it comes and goes.
      Right   : constant Natural := Natural'Max (Margin, Scrollbar_Width (Layout));
      Sides   : constant Natural := Guikit.Layout.Saturating_Add (Margin, Right);
      Padded  : constant Boolean :=
        Layout.Main_Width > Sides
        and then Layout.Main_Height > Guikit.Layout.Saturating_Multiply (Margin, 2);
      Padding : constant Natural := (if Padded then Margin else 0);
   begin
      return
        (X      => Guikit.Layout.Saturating_Add (Layout.Main_X, Padding),
         Y      => Guikit.Layout.Saturating_Add (Layout.Main_Y, Padding),
         Width  => Layout.Main_Width - (if Padded then Sides else 0),
         --  Padded above only: rows run down to the bottom bar, so the strip
         --  above it is never a row's worth of space no row may use.
         Height => Layout.Main_Height - Padding);
   end Main_Content_Rect;
