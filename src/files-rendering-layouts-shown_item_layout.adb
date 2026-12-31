separate (Files.Rendering.Layouts)
   function Shown_Item_Layout
     (Snapshot    : View_Snapshot;
      Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Placed_Item_Layout
   is
      Bottom : constant Natural := Guikit.Layout.Saturating_Add (Layout.Main_Y, Layout.Main_Height);
      Result : Placed_Item_Layout :=
        Place_Item_Layout
          (Snapshot, Layout, Line_Height,
           Extra_Height => Calculate_Main_View_Layout (Snapshot, Layout, Line_Height).Row_Stride);
   begin
      for Cell of Result.Cells loop
         Cell.Height := (if Cell.Y >= Bottom then 0 else Natural'Min (Cell.Height, Bottom - Cell.Y));
      end loop;
      return Result;
   end Shown_Item_Layout;
