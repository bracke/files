with Files.Preference_Types;
separate (Files.Rendering.Layouts)
   function Calculate_Main_View_Layout
     (Snapshot    : View_Snapshot;
      Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Main_View_Layout
   is
      Content      : constant Content_Rectangle := Main_Content_Rect (Layout);
      Content_W    : constant Natural := Content.Width;
      View_H       : constant Natural := Content.Height;
      Count        : constant Natural := Natural (Snapshot.Items.Length);
      Metrics      : constant Guikit.Item_Grid.Cell_Metrics :=
        Metrics_For (Snapshot.View_Mode, Content_W, Line_Height);
      Cell_W       : constant Natural := Metrics.Width;
      Cell_H       : constant Natural := Metrics.Height;
      --  As the grid places them (Place_Layout): one column in Details.
      Columns      : constant Positive :=
        (if Snapshot.View_Mode = Files.Preference_Types.Details or else Cell_W = 0
         then 1
         else Guikit.Item_Grid.Grid_Columns (Content_W, Cell_W, Line_Height));
      Rows         : constant Natural := (if Count = 0 then 0 else 1 + (Count - 1) / Columns);
      Row_Content_H : constant Natural :=
        (if Rows = 0 then 0
         elsif Snapshot.View_Mode = Files.Preference_Types.Details
         then Guikit.Layout.Saturating_Multiply (Rows, Cell_H)
         else Guikit.Layout.Saturating_Add
           (Guikit.Layout.Saturating_Multiply (Rows, Cell_H),
            Guikit.Layout.Saturating_Multiply (Rows - 1, Main_Grid_Gap (Line_Height))));
      --  Details shows a sticky column header; its rows scroll in the area
      --  BELOW it. The scrollbar's viewport and track are therefore the rows
      --  area (View_H minus the header), starting below the header -- otherwise
      --  the track spans the non-scrolling header band and the ends misalign.
      Header_H      : constant Natural :=
        (if Snapshot.View_Mode = Files.Preference_Types.Details
         then Details_Header_Height (View_H, Line_Height)
         else 0);
      Viewport_H    : constant Natural := (if View_H > Header_H then View_H - Header_H else 0);
      Content_Total_H : constant Natural := Row_Content_H;
      --  Snap the scroll offset to whole row periods so partially-scrolled
      --  rows at the top don't leave a visible empty band. Icons modes lay
      --  out rows on Cell_H + Main_Grid_Gap (Line_Height) centers; Details has no row gap
      --  so the period is just Cell_H.
      Row_Stride   : constant Natural :=
        (if Snapshot.View_Mode = Files.Preference_Types.Details
         then Cell_H
         else Guikit.Layout.Saturating_Add (Cell_H, Main_Grid_Gap (Line_Height)));
      Overflow_H   : constant Natural :=
        (if Content_Total_H > Viewport_H then Content_Total_H - Viewport_H else 0);
      --  The end of the list is a whole row period too, the next one up from
      --  what the rows overflow by: the last row then fits whole with the
      --  rows still starting at the top, and the space that is no row's is
      --  below the last one, not an empty band under the header.
      Max_Scroll   : constant Natural :=
        (if Row_Stride = 0 or else Overflow_H = 0 then Overflow_H
         else Guikit.Layout.Saturating_Multiply
                (Overflow_H / Row_Stride + (if Overflow_H mod Row_Stride = 0 then 0 else 1), Row_Stride));
      Requested_Px : constant Natural :=
        Guikit.Layout.Saturating_Multiply (Snapshot.Main_View_Scroll_Lines, Line_Height);
      Bounded_Px   : constant Natural := Natural'Min (Requested_Px, Max_Scroll);
      Scroll_Px    : constant Natural :=
        (if Row_Stride > 0 and then Bounded_Px < Max_Scroll
         then (Bounded_Px / Row_Stride) * Row_Stride
         else Bounded_Px);
      Bar_W        : constant Natural := Natural'Min (Scrollbar_Width (Layout), Layout.Main_Width);
      Thumb        : constant Guikit.Layout.Scrollbar_Thumb :=
        Guikit.Layout.Calculate_Scrollbar_Thumb
          (Track_Length    => Viewport_H,
           Visible_Amount  => Viewport_H,
           Total_Amount    => Content_Total_H,
           Scroll_Position => Scroll_Px,
           Max_Scroll      => Max_Scroll,
           Min_Length      => Line_Height);
      Visible      : constant Boolean := Bar_W > 0 and then Thumb.Length > 0;
      Thumb_H      : constant Natural := Thumb.Length;
      Track_Top    : constant Natural := Guikit.Layout.Saturating_Add (Content.Y, Header_H);
      Thumb_Y      : constant Natural := Guikit.Layout.Saturating_Add (Track_Top, Thumb.Offset);
   begin
      return
        (Columns           => Columns,
         Content_Height    => Content_Total_H,
         Scroll_Pixels     => Scroll_Px,
         Scrollbar_Visible => Visible,
         Scrollbar_X       =>
           (if Visible then Guikit.Layout.Saturating_Add (Layout.Main_X, Layout.Main_Width - Bar_W) else 0),
         Scrollbar_Y       => (if Visible then Track_Top else 0),
         Scrollbar_Thumb_Y => (if Visible then Thumb_Y else 0),
         Scrollbar_Width   => (if Visible then Bar_W else 0),
         Scrollbar_Height  => Thumb_H,
         Scrollbar_Track_Height => (if Visible then Viewport_H else 0),
         Cell_Height       => Cell_H,
         Row_Stride        => Row_Stride,
         Viewport_Height   => Viewport_H,
         Max_Scroll_Pixels => Max_Scroll);
   end Calculate_Main_View_Layout;
