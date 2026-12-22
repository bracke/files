with Files.Preference_Types;
separate (Files.Rendering.Layouts)
   --  Lay out the visible detail columns left to right across the row content
   --  area. The mandatory name column starts after the icon gutter and absorbs
   --  whatever width the visible fixed-width columns leave behind; each
   --  toggleable column takes its customized width (clamped to the minimum) or a
   --  proportional default. The sticky header, the header hit-test, and every
   --  item row share this function so their columns always align.
   --
   --  @param Visible Per-column visibility flags.
   --  @param Widths Per-column customized widths (zero means default).
   --  @param Order Left-to-right permutation of the columns (name pinned first).
   --  @param Content_X Left edge of the detail content area.
   --  @param Content_W Width of the detail content area.
   --  @param Line_Height Text line height in pixels.
   --  @param Pad Row content padding applied before the icon gutter.
   --  @return Per-column geometry for the visible columns.
   function Compute_Detail_Columns
     (Visible     : Files.Preference_Types.Detail_Column_Visibility;
      Widths      : Files.Preference_Types.Detail_Column_Widths;
      Order       : Files.Preference_Types.Detail_Column_Order;
      Content_X   : Natural;
      Content_W   : Natural;
      Line_Height : Positive;
      Pad         : Natural;
      Icon_Zoom   : Positive := 100)
      return Detail_Column_Geometry_Array
   is
      use type Files.Preference_Types.Detail_Column;
      --  The icon's width. The name's own column padding is the whole gap
      --  between the icon and the name, as in the small-icon view.
      --  The icon's gutter: as wide as the (zoomed) icon, a line at the least.
      Icon_Gap  : constant Natural :=
        Natural'Max
          (Line_Height,
           Guikit.Item_Grid.Cell_Metrics_For (Guikit.Item_Grid.Details, Content_W, Line_Height, Icon_Zoom).Icon_Size);
      Base_X    : constant Natural :=
        Guikit.Layout.Saturating_Add (Guikit.Layout.Saturating_Add (Content_X, Pad), Icon_Gap);
      Available : constant Natural :=
        (if Content_W > Guikit.Layout.Saturating_Add (Icon_Gap, Guikit.Layout.Saturating_Multiply (Pad, 2))
         then Content_W - Icon_Gap - Guikit.Layout.Saturating_Multiply (Pad, 2)
         else 0);
      Min_Name  : constant Natural := Natural'Min (Available, Guikit.Layout.Saturating_Multiply (Line_Height, 5));
      Result    : Detail_Column_Geometry_Array;
      Fixed_Sum : Natural := 0;
      Cursor    : Natural;
   begin
      --  Size each visible optional column in stored order, so the per-column
      --  width clamp (which reserves the name column's minimum) is applied in
      --  the same visual sequence the columns will be laid out.
      for Slot in Order'Range loop
         declare
            Column : constant Files.Preference_Types.Detail_Column := Order (Slot);
         begin
            if Column /= Files.Preference_Types.Name_Column and then Visible (Column) then
               declare
                  --  A stored width is in reference units (pixels at
                  --  Guikit.Layout.Reference_Line_Height), so it shows the
                  --  same number of characters at any line height.
                  Raw   : constant Natural :=
                    (if Widths (Column) > 0
                     then Guikit.Layout.Scaled
                            (Natural'Max (Widths (Column), Files.Preference_Types.Minimum_Detail_Column_Width),
                             Line_Height)
                     else Default_Detail_Column_Width (Column, Line_Height));
                  Room  : constant Natural :=
                    (if Available > Guikit.Layout.Saturating_Add (Fixed_Sum, Min_Name)
                     then Available - Fixed_Sum - Min_Name
                     else 0);
                  Width : constant Natural := Natural'Min (Raw, Room);
               begin
                  Result (Column) := (Visible => True, X => 0, Width => Width);
                  Fixed_Sum := Guikit.Layout.Saturating_Add (Fixed_Sum, Width);
               end;
            end if;
         end;
      end loop;

      Result (Files.Preference_Types.Name_Column) :=
        (Visible => True,
         X       => Base_X,
         Width   => (if Available > Fixed_Sum then Available - Fixed_Sum else 0));

      --  Place columns left to right: the name column absorbs the remainder in
      --  the first slot, then the visible optional columns follow in stored
      --  order.
      Cursor := Guikit.Layout.Saturating_Add (Base_X, Result (Files.Preference_Types.Name_Column).Width);
      for Slot in Order'Range loop
         declare
            Column : constant Files.Preference_Types.Detail_Column := Order (Slot);
         begin
            if Column /= Files.Preference_Types.Name_Column and then Result (Column).Visible then
               Result (Column).X := Cursor;
               Cursor := Guikit.Layout.Saturating_Add (Cursor, Result (Column).Width);
            end if;
         end;
      end loop;

      return Result;
   end Compute_Detail_Columns;
