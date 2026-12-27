with Guikit.Text_Preview;
separate (Files.Rendering.Build_Frame_Commands.Draw_Popups)
   --  The Quick Look panel, drawn from its own part of the snapshot.
   procedure Draw_Quick_Look (Look : Quick_Look_Snapshot) is
      QL      : constant Quick_Look_Layout := Calculate_Quick_Look_Layout (Layout, Line_Height);
      --  The panel's padding, which also spaces the info content's icon.
      Margin  : constant Natural := Titled_Panel_Padding (Line_Height);

      --  The bar down the panel's right edge, when it has one.
      procedure Draw_Bar_Down (Bar : Preview_Bar) is
      begin
         if Bar.Visible then
            Guikit.Widgets.Draw_Scrollbar
              (Rectangles   => Result.Overlay_Rectangles,
               Clip_Width   => Layout.Width,
               Clip_Height  => Layout.Height,
               Track_X      => Bar.Track_X,
               Track_Y      => Bar.Track_Y,
               Track_Width  => Bar.Thickness,
               Track_Height => Bar.Track_Length,
               Thumb_Y      => Bar.Track_Y + Bar.Thumb_Offset,
               Thumb_Height => Bar.Thumb_Length,
               Track_Color  => Pane_Color,
               Thumb_Color  => Accent_Gray_Color,
               Grip_Color   => Muted_Text_Color);
         end if;
      end Draw_Bar_Down;

      --  At full size: the part shown at its own size, centred where the
      --  image is smaller than the box, and a scroll bar along each side it
      --  is larger on, the box less their room being what is shown.
      procedure Draw_Full_Size is
         Bar   : constant Natural := Preview_Scrollbar_Width (Layout);
         Box_W : constant Natural := Natural'Max (0, QL.Content_Width - Bar);
         Box_H : constant Natural := Natural'Max (0, QL.Content_Height - Bar);
         IW    : constant Natural := Look.Image_Width;
         IH    : constant Natural := Look.Image_Height;
         Img_X : constant Natural := Guikit.Layout.Saturating_Add (QL.Content_X, Centered (Box_W, IW));
         Img_Y : constant Natural := Guikit.Layout.Saturating_Add (QL.Content_Y, Centered (Box_H, IH));
         Bars  : constant Preview_Bars := Calculate_Preview_Bars (Look, QL, Layout, Line_Height);
      begin
         Result.Icons.Append
           (Icon_Command'
              (X                => Img_X,
               Y                => Img_Y,
               Size             => IW,
               Icon_Id          => To_Unbounded_String (Files.File_Types.Icon_Name (Look.Icon)),
               Theme_Name       => To_Unbounded_String (Icon_Theme_Name),
               Thumbnail_Width  => IW,
               Thumbnail_Height => IH,
               Thumbnail_Pixels => Look.Image_Pixels,
               Overlay          => True,
               Draw_Width       => IW,
               Draw_Height      => IH,
               Base_Color       => Atlas_Base_Color (Files.File_Types.Icon_Name (Look.Icon)),
               others           => <>));
         --  Down the right and along the bottom: how much of the image is
         --  shown each way, and where.
         Draw_Bar_Down (Bars.Down);
         if Bars.Across.Visible then
            Result.Overlay_Rectangles.Append
              (Rectangle_Command'
                 (X => Bars.Across.Track_X, Y => Bars.Across.Track_Y, Width => Bars.Across.Track_Length,
                  Height => Bars.Across.Thickness, Color => Pane_Color));
            Result.Overlay_Rectangles.Append
              (Rectangle_Command'
                 (X => Bars.Across.Track_X + Bars.Across.Thumb_Offset, Y => Bars.Across.Track_Y,
                  Width => Bars.Across.Thumb_Length, Height => Bars.Across.Thickness, Color => Accent_Gray_Color));
         end if;
      end Draw_Full_Size;

      --  An image: the decoded pixels fitted to the content box, or a note
      --  that there is nothing to show.
      procedure Draw_Image_Content is
      begin
         if Look.Full_Width > 0 and then Look.Image_Width > 0 and then Look.Image_Height > 0
           and then not Guikit.Shared_Bytes.Is_Empty (Look.Image_Pixels)
         then
            Draw_Full_Size;
         elsif not Guikit.Shared_Bytes.Is_Empty (Look.Image_Pixels)
           and then Look.Image_Width > 0
           and then Look.Image_Height > 0
         then
            declare
               IW : constant Natural := Look.Image_Width;
               IH : constant Natural := Look.Image_Height;
               CW : constant Natural := QL.Content_Width;
               CH : constant Natural := QL.Content_Height;
               --  Fit the image inside the content box preserving aspect.
               Height_Bound : constant Boolean :=
                 Guikit.Layout.Saturating_Multiply (IW, CH) <= Guikit.Layout.Saturating_Multiply (IH, CW);
               Fit_W  : constant Natural :=
                 (if Height_Bound then Guikit.Layout.Saturating_Multiply (IW, CH) / IH else CW);
               Fit_H  : constant Natural :=
                 (if Height_Bound then CH else Guikit.Layout.Saturating_Multiply (IH, CW) / IW);
               --  Zoomed out, that much smaller; zoomed in, the pixels are
               --  the part shown already and fill the box as a whole image.
               Shrink : constant Positive := Natural'Min (100, Look.Zoom);
               Draw_W : constant Natural := Guikit.Layout.Saturating_Multiply (Fit_W, Shrink) / 100;
               Draw_H : constant Natural := Guikit.Layout.Saturating_Multiply (Fit_H, Shrink) / 100;
               Img_X  : constant Natural :=
                 Guikit.Layout.Saturating_Add (QL.Content_X, Centered (CW, Draw_W));
               Img_Y  : constant Natural :=
                 Guikit.Layout.Saturating_Add (QL.Content_Y, Centered (CH, Draw_H));
            begin
               if Draw_W > 0 and then Draw_H > 0 then
                  --  One icon command carrying the decoded pixels; the
                  --  atlas gives it a high-resolution tile and it draws
                  --  at its aspect-correct size.
                  Result.Icons.Append
                    (Icon_Command'
                       (X                => Img_X,
                        Y                => Img_Y,
                        Size             => Draw_W,
                        Icon_Id          =>
                          To_Unbounded_String (Files.File_Types.Icon_Name (Look.Icon)),
                        Theme_Name       => To_Unbounded_String (Icon_Theme_Name),
                        Thumbnail_Width  => IW,
                        Thumbnail_Height => IH,
                        Thumbnail_Pixels => Look.Image_Pixels,
                        Overlay          => True,
                        Draw_Width       => Draw_W,
                        Draw_Height      => Draw_H,
                        Base_Color       =>
                          Atlas_Base_Color (Files.File_Types.Icon_Name (Look.Icon)),
                        others           => <>));
               end if;
            end;
         else
            Add_Overlay_Text
              (QL.Content_X, QL.Content_Y, QL.Content_Width, Line_Height,
               Localized ("quick_look.empty"), Muted_Text_Color);
         end if;
      end Draw_Image_Content;

      --  Text: as many lines as fit, the last one marking what was left out.
      --  Text: wrapped to the panel, scrolled, and coloured as the source
      --  the file's name says it is (Guikit.Text_Preview), with the note
      --  that the file goes on past the preview after its last line.
      procedure Draw_Text_Content is
         function Line (Index : Positive) return String is (To_String (Look.Text_Lines (Index)));
      begin
         Guikit.Text_Preview.Draw
           (Result.Overlay_Rectangles, Result.Overlay_Text, Layout.Width, Layout.Height,
            QL.Content_X, QL.Content_Y, QL.Content_Width, QL.Content_Height,
            Natural (Look.Text_Lines.Length), Line'Access,
            File_Name   => To_String (Look.Name),
            Scroll      => Look.Text_Scroll,
            Note        => (if Look.Text_Truncated then To_String (Localized ("quick_look.truncated")) else ""),
            Line_Height => Line_Height,
            Show_Mark   => False);
         --  A bar to take hold of at the panel's edge, in place of the slim mark.
         Draw_Bar_Down (Calculate_Preview_Bars (Look, QL, Layout, Line_Height).Down);
      end Draw_Text_Content;

      --  Anything else: the type icon, then its file type and size.
      procedure Draw_Info_Content is
         Text_Height : constant Natural := Guikit.Layout.Saturating_Multiply (Line_Height, 2);
         Reserved_H  : constant Natural :=
           Guikit.Layout.Saturating_Add (Margin, Text_Height);
         Icon_Height_Available : constant Natural :=
           (if QL.Content_Height > Reserved_H
            then QL.Content_Height - Reserved_H
            else 0);
         Icon_Size : constant Natural :=
           Natural'Min
             (Guikit.Layout.Saturating_Multiply (Line_Height, 3),
              Natural'Min (QL.Content_Width, Icon_Height_Available));
         Content_End_Y : constant Natural :=
           Guikit.Layout.Saturating_Add (QL.Content_Y, QL.Content_Height);
         Row_Y     : Natural :=
           Guikit.Layout.Saturating_Add
             (QL.Content_Y,
              Guikit.Layout.Saturating_Add
                (Icon_Size, (if Icon_Size > 0 then Margin else 0)));
         Size_Value : constant UString :=
           (if Look.Size_Available
            then To_Unbounded_String (Size_Text (Look.Size))
            else Localized ("status.missing_metadata"));
      begin
         if Icon_Size > 0 then
            Result.Icons.Append
              (Icon_Command'
                 (X                => QL.Content_X,
                  Y                => QL.Content_Y,
                  Size             => Icon_Size,
                  Icon_Id          =>
                    To_Unbounded_String (Files.File_Types.Icon_Name (Look.Icon)),
                  Theme_Name       => To_Unbounded_String (Icon_Theme_Name),
                  Thumbnail_Width  => 0,
                  Thumbnail_Height => 0,
                  Thumbnail_Pixels => Guikit.Shared_Bytes.Empty,
                  Overlay          => True,
                  Draw_Width       => 0,
                  Draw_Height      => 0,
                  Base_Color       =>
                    Atlas_Base_Color (Files.File_Types.Icon_Name (Look.Icon)),
                  others           => <>));
         end if;
         if Row_Y < Content_End_Y then
            Add_Overlay_Text
              (QL.Content_X, Row_Y, QL.Content_Width,
               Natural'Min (Line_Height, Content_End_Y - Row_Y),
               Look.Filetype, Muted_Text_Color, Fit => True);
            Row_Y := Guikit.Layout.Saturating_Add (Row_Y, Line_Height);
         end if;
         if Row_Y < Content_End_Y then
            Add_Overlay_Text
              (QL.Content_X, Row_Y, QL.Content_Width,
               Natural'Min (Line_Height, Content_End_Y - Row_Y),
               Size_Value, Muted_Text_Color, Fit => True);
         end if;
      end Draw_Info_Content;

   begin
      --  The dialog description identifies the item being previewed and
      --  updates as keyboard navigation changes the selection. The title is
      --  the previewed item's name, which also serves as the content marker
      --  tests assert on for every kind.
      Draw_Titled_Panel
        (QL.X, QL.Y, QL.Width, QL.Height, QL.Title_X, QL.Title_Y, QL.Title_W, QL.Close_Button,
         Title       => Look.Name,
         Name        => Localized ("accessibility.quick_look"),
         Description => Look.Name);

      --  The Open button: what a double click on the item does.
      if QL.Open_Width > 0 then
         Guikit.Widgets.Draw_Button
           (Rectangles      => Result.Overlay_Rectangles,
            Text            => Result.Overlay_Text,
            Clip_Width      => Layout.Width,
            Clip_Height     => Layout.Height,
            X               => QL.Open_X,
            Y               => QL.Open_Y,
            Width           => QL.Open_Width,
            Height          => QL.Open_Height,
            Fill_Color      =>
              (if Is_Pressed (QL.Open_X, QL.Open_Y, QL.Open_Width, QL.Open_Height) then Pressed_Color
               elsif Is_Hovered (QL.Open_X, QL.Open_Y, QL.Open_Width, QL.Open_Height) then Hover_Color
               else Overlay_Color),
            Border_Color    => Border_Color,
            Padding         => Files.Rendering.Layouts.Field_Padding (Line_Height),
            Label_Text      => Localized ("command.file.open"),
            Label_Truncated => False,
            Label_Height    => Line_Height,
            Label_Color     => Text_Color);
         Add_Accessibility_Node
           (Role_Button, QL.Open_X, QL.Open_Y, QL.Open_Width, QL.Open_Height,
            Localized ("command.file.open"));
      end if;

      --  The Full size button, an image's: pressed in while it is on.
      if QL.Full_Width > 0 and then Files.Quick_Look."=" (Look.Kind, Files.Quick_Look.Image_Content) then
         Guikit.Widgets.Draw_Button
           (Rectangles      => Result.Overlay_Rectangles,
            Text            => Result.Overlay_Text,
            Clip_Width      => Layout.Width,
            Clip_Height     => Layout.Height,
            X               => QL.Full_X,
            Y               => QL.Full_Y,
            Width           => QL.Full_Width,
            Height          => QL.Full_Height,
            Fill_Color      =>
              (if Look.Full_Size or else Is_Pressed (QL.Full_X, QL.Full_Y, QL.Full_Width, QL.Full_Height)
               then Pressed_Color
               elsif Is_Hovered (QL.Full_X, QL.Full_Y, QL.Full_Width, QL.Full_Height) then Hover_Color
               else Overlay_Color),
            Border_Color    => Border_Color,
            Padding         => Files.Rendering.Layouts.Field_Padding (Line_Height),
            Label_Text      => Localized ("command.view.preview_full_size"),
            Label_Truncated => False,
            Label_Height    => Line_Height,
            Label_Color     => Text_Color);
         Add_Accessibility_Node
           (Role_Button, QL.Full_X, QL.Full_Y, QL.Full_Width, QL.Full_Height,
            Localized ("command.view.preview_full_size"));
      end if;

      --  The Full screen button: pressed in while the window is.
      if QL.Screen_Width > 0 then
         Guikit.Widgets.Draw_Button
           (Rectangles      => Result.Overlay_Rectangles,
            Text            => Result.Overlay_Text,
            Clip_Width      => Layout.Width,
            Clip_Height     => Layout.Height,
            X               => QL.Screen_X,
            Y               => QL.Screen_Y,
            Width           => QL.Screen_Width,
            Height          => QL.Screen_Height,
            Fill_Color      =>
              (if Look.Full_Screen or else Is_Pressed (QL.Screen_X, QL.Screen_Y, QL.Screen_Width, QL.Screen_Height)
               then Pressed_Color
               elsif Is_Hovered (QL.Screen_X, QL.Screen_Y, QL.Screen_Width, QL.Screen_Height) then Hover_Color
               else Overlay_Color),
            Border_Color    => Border_Color,
            Padding         => Files.Rendering.Layouts.Field_Padding (Line_Height),
            Label_Text      => Localized ("command.view.full_screen"),
            Label_Truncated => False,
            Label_Height    => Line_Height,
            Label_Color     => Text_Color);
         Add_Accessibility_Node
           (Role_Button, QL.Screen_X, QL.Screen_Y, QL.Screen_Width, QL.Screen_Height,
            Localized ("command.view.full_screen"));
      end if;

      case Look.Kind is
         when Files.Quick_Look.Image_Content =>
            Draw_Image_Content;
         when Files.Quick_Look.Text_Content =>
            Draw_Text_Content;
         when Files.Quick_Look.Info_Content =>
            Draw_Info_Content;
      end case;
   end Draw_Quick_Look;
