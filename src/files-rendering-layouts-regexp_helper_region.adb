with Guikit.Row_Form;
separate (Files.Rendering.Layouts)
   function Regexp_Helper_Region
     (Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Guikit.Layout.Settings_Pane_Layout
   is
      use Guikit.Layout;
      --  Where the blocks stand, six blocks and the button that adds one,
      --  and below two lines the nine rows about the expression and the
      --  names it matches. More blocks scroll.
      Rows  : constant := 17;
      Lines : constant := 2;
      Edge  : constant Natural := Scaled (8, Line_Height);
      Room  : constant Natural := (if Layout.Width > 2 * Edge then Layout.Width - 2 * Edge else Layout.Width);
      Tall  : constant Natural := (if Layout.Height > 2 * Edge then Layout.Height - 2 * Edge else Layout.Height);
      Box_W : constant Natural := Natural'Min (Room, Scaled (1_000, Line_Height));
      Box_H : constant Natural := Natural'Min (Tall, Guikit.Row_Form.Height_For (Rows, Lines, Line_Height));
   begin
      return
        (X      => (Layout.Width - Box_W) / 2,
         Y      => (Layout.Height - Box_H) / 2,
         Width  => Box_W,
         Height => Box_H,
         others => <>);
   end Regexp_Helper_Region;
