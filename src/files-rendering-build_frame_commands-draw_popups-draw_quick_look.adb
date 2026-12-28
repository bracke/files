with Guikit.Text_Preview;
separate (Files.Rendering.Build_Frame_Commands.Draw_Popups)
   --  The Quick Look panel, drawn from its own part of the snapshot.
   procedure Draw_Quick_Look (Look : Quick_Look_Snapshot) is
      QL      : constant Quick_Look_Layout := Calculate_Quick_Look_Layout (Layout, Line_Height);
      --  The panel's padding, which also spaces the info content's icon.
      Margin  : constant Natural := Titled_Panel_Padding (Line_Height);
      --  Drawn in a window of its own, rather than over the view.
      Own_Window : constant Boolean := Snapshot.Preview_Window;

      --  A bar along the panel's edge, when it has one.
      procedure Draw_Bar (Bar : Preview_Bar; Across : Boolean := False) is
      begin
         if Bar.Visible then
            Guikit.Widgets.Draw_Scrollbar
              (Rectangles   => Result.Overlay_Rectangles,
               Clip_Width   => Layout.Width,
               Clip_Height  => Layout.Height,
               Track_X      => Bar.Track_X,
               Track_Y      => Bar.Track_Y,
               Track_Length => Bar.Track_Length,
               Thumb        => (Length => Bar.Thumb_Length, Offset => Bar.Thumb_Offset),
               Line_Height  => Line_Height,
               Room         => Bar.Thickness,
               Across       => Across);
         end if;
      end Draw_Bar;

      --  At full size: the part shown at its own size, centred where the
      --  image is smaller than the box, and a scroll bar along each side it
      --  is larger on, the box less their room being what is shown.
      procedure Draw_Full_Size is
         Bar   : constant Natural := Preview_Scrollbar_Width (Layout);
         Box_W : constant Natural := QL.Content_Width;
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
         Draw_Bar (Bars.Down);
         Draw_Bar (Bars.Across, Across => True);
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
               --  A document's page is drawn as large as it is to be shown:
               --  scaled only until it is drawn anew for a smaller box.
               As_Is  : constant Boolean := Look.Drawn_To_Size and then IW <= CW and then IH <= CH;
               Draw_W : constant Natural :=
                 (if As_Is then IW elsif Look.Drawn_To_Size then Fit_W
                  else Guikit.Layout.Saturating_Multiply (Fit_W, Shrink) / 100);
               Draw_H : constant Natural :=
                 (if As_Is then IH elsif Look.Drawn_To_Size then Fit_H
                  else Guikit.Layout.Saturating_Multiply (Fit_H, Shrink) / 100);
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
            Show_Mark   => False,
            Matches     => Look.Matches,
            Current     => Look.Current_Match);
         --  A bar to take hold of at the panel's edge, in place of the slim mark.
         Draw_Bar (Calculate_Preview_Bars (Look, QL, Layout, Line_Height).Down);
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

      --  The toolbar: the window's own look, and the preview's buttons. A
      --  preview's window has its band drawn as every window's
      --  (Draw_Window_Chrome).
      procedure Draw_Preview_Toolbar is
      begin
         if QL.Toolbar_Height = 0 then
            return;
         end if;
         if not Own_Window then
            Add_Overlay_Rect (QL.X, QL.Toolbar_Y, QL.Width, QL.Toolbar_Height, Toolbar_Color);
            Add_Overlay_Rect (QL.X, QL.Toolbar_Y + QL.Toolbar_Height - 1, QL.Width, 1, Border_Color);
         end if;
         Add_Accessibility_Node
           (Role_Toolbar, QL.X, QL.Toolbar_Y, QL.Width, QL.Toolbar_Height, Localized ("accessibility.toolbar"));
         --  The search field is a toolbar field (Draw_Toolbar draws it); a
         --  screen reader's request on it is answered by focusing it
         --  (Files.Events.Translate_Field_Request matches exactly this box).
         if Look.Searchable then
            declare
               Field : constant Field_Text_Region := Preview_Search_Region (Layout.Width, Line_Height);
            begin
               if Field.Field_Width > 0 then
                  Add_Accessibility_Node
                    (Role_Text_Input, Field.Field_X, Toolbar_Box_Y (QL.Toolbar_Y, Line_Height),
                     Field.Field_Width, Guikit.Layout.Toolbar_Input_Height (Line_Height),
                     Localized ("filter.placeholder"), Look.Search_Text,
                     Enabled => True,
                     Focused => Snapshot.Focus = Files.UI_Types.Focus_Preview_Search);
               end if;
            end;
         end if;
         for Button in Preview_Button loop
            if Has_Preview_Button (Look, Button) then
               Draw_Toolbar_Button
                 (Command  => Preview_Button_Commands (Button),
                  X        => QL.Buttons (Button).X,
                  Y        => QL.Buttons (Button).Y,
                  Button_W => QL.Buttons (Button).Width,
                  Button_H => QL.Buttons (Button).Height,
                  On       =>
                    (case Button is
                        when Open_Button        => False,
                        when Full_Screen_Button => Look.Full_Screen,
                        when Full_Size_Button   => Look.Full_Size,
                        when Previous_Page_Button | Next_Page_Button => False),
                  Enabled  =>
                    (case Button is
                        when Previous_Page_Button => Look.Page > 1,
                        when Next_Page_Button     => Look.Page < Look.Page_Count,
                        when others               => True),
                  Overlay  => not Own_Window);
            end if;
         end loop;
         --  Between the page buttons, the page shown and how many there are.
         if Look.Page_Count > 0 and then QL.Page_Label.Width > 0 then
            declare
               Label  : constant UString :=
                 To_Unbounded_String (Count_Of (Look.Page, Look.Page_Count));
               Text_W : constant Natural :=
                 Natural'Min
                     (QL.Page_Label.Width,
                      Guikit.Layout.Label_Pixel_Width
                        (To_String (Label), Guikit.Layout.Caret_Advance_Width (Line_Height)));
               Text_X : constant Natural := QL.Page_Label.X + (QL.Page_Label.Width - Text_W) / 2;
               Text_Y : constant Natural := QL.Page_Label.Y + Centered (QL.Page_Label.Height, Line_Height);
            begin
               Add_Overlay_Text (Text_X, Text_Y, Text_W, Line_Height, Label, Text_Color, Fit => True);
               Add_Accessibility_Node
                 (Role_Static_Text, QL.Page_Label.X, QL.Page_Label.Y, QL.Page_Label.Width, QL.Page_Label.Height,
                  Label);
            end;
         end if;
      end Draw_Preview_Toolbar;

   begin
      --  The dialog description identifies the item being previewed and
      --  updates as keyboard navigation changes the selection.
      if Own_Window then
         --  The panel is the window below its toolbar, and has no frame.
         Result.Accessibility.Clear;
         Add_Overlay_Rect (QL.X, QL.Body_Y, QL.Width, QL.Height - (QL.Body_Y - QL.Y), Pane_Color);
         Add_Accessibility_Node
           (Role_Dialog, QL.X, QL.Y, QL.Width, QL.Height, Localized ("accessibility.quick_look"), Look.Name);
      else
         --  The title is the previewed item's name.
         Draw_Titled_Panel
           (QL.X, QL.Y, QL.Width, QL.Height, QL.Title_X, QL.Title_Y, QL.Title_W, QL.Close_Button,
            Title       => Look.Name,
            Name        => Localized ("accessibility.quick_look"),
            Description => Look.Name);
      end if;
      Draw_Preview_Toolbar;

      case Look.Kind is
         when Files.Quick_Look.Image_Content =>
            Draw_Image_Content;
         when Files.Quick_Look.Text_Content =>
            Draw_Text_Content;
         when Files.Quick_Look.Info_Content =>
            Draw_Info_Content;
      end case;
   end Draw_Quick_Look;
