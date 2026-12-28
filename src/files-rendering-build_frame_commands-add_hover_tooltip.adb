separate (Files.Rendering.Build_Frame_Commands)
   procedure Add_Hover_Tooltip is
      Padding   : constant Natural := Guikit.Layout.Tooltip_Padding (Line_Height);
      Margin    : constant Natural := Guikit.Layout.Tooltip_Margin (Line_Height);
      Cell_W    : constant Natural := Guikit.Layout.Caret_Advance_Width (Line_Height);
      Max_Tip_W : constant Natural :=
        (if Width > 2 * Margin then Width - 2 * Margin else Width);

      --  Lay out and draw Raw, Text_W pixels at most, beside the pointer.
      procedure Draw_Tip (Raw : String; Text_W : Positive) is
         Rows : UString;

         procedure Add_Row (Row : Natural; First : Integer; Last : Integer) is
         begin
            if Row > 0 then
               Append (Rows, ASCII.LF);
            end if;
            Append (Rows, Raw (First .. Last));
         end Add_Row;
      begin
         --  Wrapped as the info pane wraps (For_Each_Wrapped_Line), so the
         --  same text breaks the same way in both; a box too narrow to wrap
         --  in keeps the rows Raw already holds.
         if Text_W < Cell_W then
            Rows := To_Unbounded_String (Raw);
         else
            For_Each_Wrapped_Line (Raw, Text_W, Line_Height, Add_Row'Access);
         end if;
         --  A level of its own, which hides what is under it.
         Begin_Overlay_Level;
         Guikit.Widgets.Draw_Hover_Tooltip
           (Result.Overlay_Rectangles, Result.Overlay_Text, Layout.Width, Layout.Height,
            Pointer_X   => Hover_X,
            Pointer_Y   => Hover_Y,
            Label       => To_String (Rows),
            Line_Height => Line_Height);
      end Draw_Tip;
   begin
      if not Has_Hover or else Has_Drag or else not Pointer.Tooltip_Ready then
         return;
      end if;

      declare
         Text_Raw   : constant String := To_String (Tooltip_At (Hover_X, Hover_Y));
         Raw_Text_W : constant Natural :=
           Guikit.Layout.Saturating_Multiply (Guikit.Utf8.Display_Units (Text_Raw), Cell_W);
         Text_W     : constant Natural :=
           (if Max_Tip_W > 2 * Padding
            then Natural'Min (Raw_Text_W, Max_Tip_W - 2 * Padding)
            else 0);
      begin
         if Text_W > 0 then
            Draw_Tip (Text_Raw, Text_W);
         end if;
      end;
   end Add_Hover_Tooltip;
