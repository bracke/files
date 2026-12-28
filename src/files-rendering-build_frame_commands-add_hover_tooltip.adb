with Ada.Containers.Vectors;
separate (Files.Rendering.Build_Frame_Commands)
   procedure Add_Hover_Tooltip is
      --  Chrome sizes at the reference line height, scaled with the text.
      Padding     : constant Natural := Guikit.Layout.Scaled (6, Line_Height);
      --  Even inset on every side; the vertical inset is derived so the box
      --  is comfortably taller than the text with matching top/bottom bands.
      Padding_V   : constant Natural :=
        Natural'Max (Padding, Guikit.Layout.Saturating_Add (Line_Height / 3, Guikit.Layout.Scaled (2, Line_Height)));
      Margin      : constant Natural := Files.Rendering.Geometry.Tooltip_Margin (Line_Height);
      Cell_W      : constant Natural := Guikit.Layout.Caret_Advance_Width (Line_Height);
      Max_Tip_W   : constant Natural :=
        (if Width > 2 * Margin then Width - 2 * Margin else Width);

      --  One drawn row of the tooltip: a slice of its text.
      type Text_Row is record
         First : Integer;
         Last  : Integer;
      end record;

      package Row_Vectors is new Ada.Containers.Vectors (Positive, Text_Row);

      --  Lay out and draw Raw, Text_W pixels at most, beside the pointer.
      procedure Draw_Tip (Raw : String; Text_W : Positive) is
         Capacity : constant Natural := Text_W / Cell_W;
         Rows     : Row_Vectors.Vector;

         procedure Add_Row (Row : Natural; First : Integer; Last : Integer) is
            pragma Unreferenced (Row);
         begin
            Rows.Append (Text_Row'(First, Last));
         end Add_Row;

         --  The rows Raw already holds, for a box too narrow to wrap in.
         procedure Split_Lines is
            First : Integer := Raw'First;
         begin
            for Position in Raw'Range loop
               if Raw (Position) = ASCII.LF then
                  Rows.Append (Text_Row'(First, Position - 1));
                  First := Position + 1;
               end if;
            end loop;
            Rows.Append (Text_Row'(First, Raw'Last));
         end Split_Lines;
      begin
         --  Wrapped as the info pane wraps (For_Each_Wrapped_Line), so the
         --  same text breaks the same way in both; the box size and the drawn
         --  rows all derive from these rows.
         if Capacity = 0 then
            Split_Lines;
         else
            For_Each_Wrapped_Line (Raw, Text_W, Line_Height, Add_Row'Access);
         end if;
         if Rows.Is_Empty then
            Rows.Append (Text_Row'(Raw'First, Raw'First - 1));
         end if;

         declare
            Line_Units  : Natural := 0;
         begin
            for Row of Rows loop
               if Row.Last >= Row.First then
                  Line_Units := Natural'Max (Line_Units, Guikit.Utf8.Display_Units (Raw (Row.First .. Row.Last)));
               end if;
            end loop;

            declare
               Draw_Text_W : constant Natural :=
                 (if Capacity > 0 and then Line_Units > 0
                  then Guikit.Layout.Saturating_Multiply (Line_Units, Cell_W) else Text_W);
               Tip_W       : constant Natural :=
                 Guikit.Layout.Saturating_Add (Draw_Text_W, Guikit.Layout.Saturating_Multiply (Padding, 2));
               Tip_H       : constant Natural :=
                 Guikit.Layout.Saturating_Add
                   (Guikit.Layout.Saturating_Multiply (Natural (Rows.Length), Line_Height),
                    Guikit.Layout.Saturating_Multiply (Padding_V, 2));

               Place   : constant Files.Rendering.Geometry.Tooltip_Placement :=
                 Files.Rendering.Geometry.Calculate_Tooltip_Placement
                   (Width, Height, Hover_X, Hover_Y, Tip_W, Tip_H, Line_Height);
               Tip_X   : constant Natural := Place.X;
               Tip_Y   : constant Natural := Place.Y;
               Label_X : constant Natural := Guikit.Layout.Saturating_Add (Tip_X, Padding);
               Line    : Natural := 0;
               --  The box has a level of its own, which hides what is under
               --  it: no text is taken out for it, as the levels count them.
               Hidden_By_Level : Text_Command_Vectors.Vector;
            begin
               --  The box and border once, then the rows on top, one line
               --  height apart.
               Begin_Overlay_Level;
               Guikit.Widgets.Draw_Tooltip_Box
                 (Rectangles   => Result.Overlay_Rectangles,
                  Text         => Hidden_By_Level,
                  Clip_Width   => Layout.Width,
                  Clip_Height  => Layout.Height,
                  Box_X        => Tip_X,
                  Box_Y        => Tip_Y,
                  Box_Width    => Tip_W,
                  Box_Height   => Tip_H);

               for Row of Rows loop
                  Add_Overlay_Text
                    (Label_X,
                     Guikit.Layout.Saturating_Add
                       (Guikit.Layout.Saturating_Add (Tip_Y, Padding_V),
                         Guikit.Layout.Saturating_Multiply (Line, Line_Height)),
                     Draw_Text_W, Line_Height, To_Unbounded_String (Raw (Row.First .. Row.Last)));
                  Line := Guikit.Layout.Saturating_Add (Line, 1);
               end loop;
            end;
         end;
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
