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

      --  Pictures are drawn over every overlay rectangle, a tooltip's box
      --  included: where one lies under the box (an image or a page in Quick
      --  Look), the box is drawn again as a picture, over it.
      procedure Cover_Pictures (X, Y, W, H : Natural) is
         Fill   : constant Icon_Rgb := Icon_Rgb_For (Pane_Color, Snapshot.Theme_Palette);
         Edge   : constant Icon_Rgb := Icon_Rgb_For (Border_Color, Snapshot.Theme_Palette);
         Pixels : Guikit.Shared_Bytes.Byte_Vectors.Vector;
      begin
         if W = 0 or else H = 0
           or else not (for some Icon of Result.Icons =>
                          Icon.Overlay and then Icon.Thumbnail_Width > 0
                          and then Icon.X < X + W and then X < Icon.X + Natural'Max (Icon.Size, Icon.Draw_Width)
                          and then Icon.Y < Y + H and then Y < Icon.Y + Natural'Max (Icon.Size, Icon.Draw_Height))
         then
            return;
         end if;
         for Row in 1 .. H loop
            for Column in 1 .. W loop
               declare
                  Ink : constant Icon_Rgb := (if Row in 1 | H or else Column in 1 | W then Edge else Fill);
               begin
                  Pixels.Append (Ink.R);
                  Pixels.Append (Ink.G);
                  Pixels.Append (Ink.B);
                  Pixels.Append (255);
               end;
            end loop;
         end loop;
         Result.Icons.Append
           (Icon_Command'
              (X                => X,
               Y                => Y,
               Size             => W,
               Thumbnail_Width  => W,
               Thumbnail_Height => H,
               Thumbnail_Pixels => Guikit.Shared_Bytes.To_Shared (Pixels),
               Overlay          => True,
               Draw_Width       => W,
               Draw_Height      => H,
               others           => <>));
      end Cover_Pictures;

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
            begin
               --  The box and border once, then the rows on top, one line
               --  height apart.
               Guikit.Widgets.Draw_Tooltip_Box
                 (Rectangles   => Result.Overlay_Rectangles,
                  Text         => Result.Overlay_Text,
                  Clip_Width   => Layout.Width,
                  Clip_Height  => Layout.Height,
                  Box_X        => Tip_X,
                  Box_Y        => Tip_Y,
                  Box_Width    => Tip_W,
                  Box_Height   => Tip_H);
               Cover_Pictures (Tip_X, Tip_Y, Clipped_Size (Tip_X, Tip_W, Layout.Width),
                               Clipped_Size (Tip_Y, Tip_H, Layout.Height));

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
