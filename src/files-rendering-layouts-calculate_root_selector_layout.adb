separate (Files.Rendering.Layouts)
   function Calculate_Root_Selector_Layout
     (Snapshot    : View_Snapshot;
      Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Root_Selector_Layout
   is
      Usual_Width     : constant Natural := Natural'Max (Layout.Width / 6,
        Guikit.Layout.Saturating_Multiply (Line_Height, 9));

      --  The width in which the longest name shows whole: beside its icon (a
      --  line and a field's padding high, as Row_Height leaves room for) and
      --  clear of the close button.
      function Names_Width return Natural is
         Cell_W : constant Natural := Guikit.Layout.Caret_Advance_Width (Line_Height);
         Widest : Natural := 0;
      begin
         for Row of Snapshot.Roots loop
            Widest := Natural'Max (Widest, Guikit.Layout.Label_Pixel_Width (To_String (Row.Label), Cell_W));
         end loop;
         return
           Guikit.Layout.Saturating_Add
             (Widest,
              Guikit.Layout.Saturating_Add
                (Guikit.Layout.Saturating_Add
                   (Guikit.Layout.Saturating_Multiply (Root_Selector_Padding (Line_Height), 3),
                    Guikit.Layout.Saturating_Add
                      (Line_Height, Guikit.Layout.Saturating_Multiply (Field_Padding (Line_Height), 2))),
                 Guikit.Layout.Close_Button_Reserve (Line_Height)));
      end Names_Width;

      Dropdown_Width  : constant Natural := Natural'Min (Layout.Width, Natural'Max (Usual_Width, Names_Width));
      Row_Height      : constant Natural :=
        Guikit.Layout.Saturating_Add
          (Guikit.Layout.Saturating_Add (Line_Height,
            Guikit.Layout.Saturating_Multiply (Field_Padding (Line_Height), 2)),
           Guikit.Layout.Saturating_Multiply (Root_Selector_Padding (Line_Height), 2));
      Wanted_Height   : constant Natural :=
        Guikit.Layout.Saturating_Add
          (Guikit.Layout.Saturating_Multiply (Natural (Snapshot.Roots.Length), Row_Height),
           Guikit.Layout.Saturating_Multiply (Root_Selector_Padding (Line_Height), 2));
      Edges           : constant Natural :=
        Guikit.Layout.Saturating_Multiply (Root_Selector_Padding (Line_Height), 2);
      --  Whole rows only: a list taller than the view is cut after its last
      --  full row, so no row is left as an empty strip at the bottom. The
      --  selection (keys, wheel) scrolls the rest into view.
      Dropdown_Height : constant Natural :=
        (if Wanted_Height <= Layout.Main_Height or else Row_Height = 0 or else Layout.Main_Height <= Edges
         then Natural'Min (Layout.Main_Height, Wanted_Height)
         else Natural'Min
                (Layout.Main_Height,
                 Guikit.Layout.Saturating_Add
                   (Guikit.Layout.Saturating_Multiply
                      (Natural'Max (1, (Layout.Main_Height - Edges) / Row_Height), Row_Height),
                    Edges)));
   begin
      if not Snapshot.Root_Selector_Open then
         return (others => <>);
      end if;

      return
        (X          => 0,
         Y          => Layout.Main_Y,
         Width      => Dropdown_Width,
         Height     => Dropdown_Height,
         Row_Height => Row_Height,
         Padding    => Root_Selector_Padding (Line_Height),
         Close_Button =>
           Panel_Close_Button (0, Layout.Main_Y, Dropdown_Width, Dropdown_Height, Line_Height));
   end Calculate_Root_Selector_Layout;
