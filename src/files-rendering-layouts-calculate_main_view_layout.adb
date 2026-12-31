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
        Metrics_For (Snapshot.View_Mode, Content_W, Line_Height, Snapshot.Icon_Zoom);
      Cell_W       : constant Natural := Metrics.Width;
      Cell_H       : constant Natural := Metrics.Height;
      --  As the grid places them (Place_Layout): one column in Details.
      Columns      : constant Positive :=
        (if Snapshot.View_Mode = Files.Preference_Types.Details or else Cell_W = 0
         then 1
         else Guikit.Item_Grid.Grid_Columns
                (Content_W, Cell_W, Item_Line_Height (Line_Height, Snapshot.View_Mode, Snapshot.Icon_Zoom)));
      Rows         : constant Natural := (if Count = 0 then 0 else 1 + (Count - 1) / Columns);
      --  Rows follow one another with no space between, in every view.
      Row_Content_H : constant Natural := Guikit.Layout.Saturating_Multiply (Rows, Cell_H);
      --  Details shows a sticky column header; its rows scroll in the area
      --  BELOW it. The scrollbar's viewport and track are therefore the rows
      --  area (View_H minus the header), starting below the header -- otherwise
      --  the track spans the non-scrolling header band and the ends misalign.
      Header_H      : constant Natural :=
        (if Snapshot.View_Mode = Files.Preference_Types.Details
         then Details_Header_Height (View_H, Line_Height)
         else 0);
      Viewport_H    : constant Natural := (if View_H > Header_H then View_H - Header_H else 0);
      --  A cell ends with an empty margin: under a large icon's two lines
      --  of name, or a small icon's line. A last row whose margin alone
      --  does not fit is shown whole, so there is nothing to scroll to.
      Item_Line     : constant Positive :=
        Item_Line_Height (Line_Height, Snapshot.View_Mode, Snapshot.Icon_Zoom);
      Padding       : constant Natural := Guikit.Item_Grid.Content_Padding (Item_Line);
      Filled_H      : constant Natural :=
        Guikit.Layout.Saturating_Add
          (Metrics.Icon_Size,
           Guikit.Layout.Saturating_Multiply (Guikit.Layout.Saturating_Add (Padding, Item_Line), 2));
      Row_Spare     : constant Natural :=
        (case Snapshot.View_Mode is
            when Files.Preference_Types.Details     => 0,
            when Files.Preference_Types.Small_Icons => Padding,
            when Files.Preference_Types.Large_Icons => (if Cell_H > Filled_H then Cell_H - Filled_H else 0));
      Rows_H        : constant Natural := Guikit.Layout.Saturating_Add (Viewport_H, Row_Spare);
      Content_Total_H : constant Natural := Row_Content_H;
      --  Snap the scroll offset to whole row periods so partially-scrolled
      --  rows at the top don't leave a visible empty band: rows are laid
      --  out a cell apart.
      Row_Stride   : constant Natural := Cell_H;
      Overflow_H   : constant Natural :=
        (if Content_Total_H > Rows_H then Content_Total_H - Rows_H else 0);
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
           --  What the view scrolls through, whole rows: sized by the
           --  content alone, the thumb of a list a few pixels too long
           --  filled the track while the view went on by a row.
           Total_Amount    =>
             (if Max_Scroll = 0 then 0 else Guikit.Layout.Saturating_Add (Viewport_H, Max_Scroll)),
           Scroll_Position => Scroll_Px,
           Max_Scroll      => Max_Scroll,
           Min_Length      => Guikit.Layout.Scrollbar_Min_Thumb (Line_Height));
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
         Viewport_Height   => Rows_H,
         Row_Spare         => Row_Spare,
         Max_Scroll_Pixels => Max_Scroll);
   end Calculate_Main_View_Layout;
