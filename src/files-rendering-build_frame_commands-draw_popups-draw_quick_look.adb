with Guikit.Text_Preview;
with Guikit.Display_Text;
separate (Files.Rendering.Build_Frame_Commands.Draw_Popups)
   --  The Quick Look panel, drawn from its own part of the snapshot.
   procedure Draw_Quick_Look (Look : Quick_Look_Snapshot) is
      QL      : constant Quick_Look_Layout := Calculate_Quick_Look_Layout
            (Layout, Line_Height, Whole => Snapshot.Preview_Window,
             Sound => Snapshot.Quick_Look.Sound.Shown,
             Switch => Snapshot.Quick_Look.Sound.Switch not in Files.Sound_Types.No_Switch);
      --  The panel's padding, which also spaces the info content's icon.
      Margin  : constant Natural := Titled_Panel_Padding (Line_Height);
      --  Drawn in a window of its own, rather than over the view.
      Own_Window : constant Boolean := Snapshot.Preview_Window;
      --  A film's picture, which the window draws under every overlay: only a
      --  window of its own has nothing else there.
      Film       : constant Preview_Image_Box :=
        (if Own_Window then Preview_Film_Place (Look, QL) else (others => <>));
      Has_Film   : constant Boolean := Film.Width > 0 and then Film.Height > 0;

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

      --  An image: the decoded pixels where Preview_Image_Place has them, or
      --  a note that there is nothing to show. At its own size it has a
      --  scroll bar along each side it is larger on: how much of it is shown
      --  each way, and where.
      procedure Draw_Image_Content is
         Box  : constant Preview_Image_Box := Preview_Image_Place (Look, QL, Layout);
         Bars : Preview_Bars;
      begin
         if Box.Width > 0 and then Box.Height > 0 then
            --  One icon command carrying the decoded pixels; the atlas gives
            --  it a high-resolution tile and it draws at its own shape.
            Result.Icons.Append
              (Icon_Command'
                 (X                => Box.X,
                  Y                => Box.Y,
                  Size             => Box.Width,
                  Icon_Id          => To_Unbounded_String (Files.File_Types.Icon_Name (Look.Icon)),
                  Theme_Name       => To_Unbounded_String (Icon_Theme_Name),
                  Thumbnail_Width  => Look.Image_Width,
                  Thumbnail_Height => Look.Image_Height,
                  Thumbnail_Pixels => Look.Image_Pixels,
                  Overlay          => True,
                  Smooth           => Look.Image_Stands_In,
                  Draw_Width       => Box.Width,
                  Draw_Height      => Box.Height,
                  others           => <>));
            if Look.Full_Width > 0 then
               Bars := Calculate_Preview_Bars (Look, QL, Layout, Line_Height);
               Draw_Bar (Bars.Down);
               Draw_Bar (Bars.Across, Across => True);
            end if;
         elsif Guikit.Shared_Bytes.Is_Empty (Look.Image_Pixels)
           or else Look.Image_Width = 0 or else Look.Image_Height = 0
         then
            Add_Overlay_Text
              (QL.Content_X, QL.Content_Y, QL.Content_Width, Line_Height,
               Localized ("quick_look.empty"), Muted_Text_Color);
         end if;
      end Draw_Image_Content;

      --  Text: wrapped to the panel, scrolled, and coloured as the source
      --  the file's name says it is (Guikit.Text_Preview), with the note
      --  that the file goes on past the preview after its last line.
      procedure Draw_Text_Content is
         function Line (Index : Positive) return String is (To_String (Look.Text_Lines (Index)));
         First : constant Positive := Natural (Result.Overlay_Text.Length) + 1;
         Area  : constant Preview_Text_Box := Preview_Text_Area (Look, QL, Line_Height);
      begin
         if not Own_Window then
            --  In the syntax theme's page, within the panel's frame.
            Add_Overlay_Rect
              (QL.Content_X, QL.Content_Y, QL.Content_Width, QL.Content_Height, Syntax_Background_Color);
         end if;
         Guikit.Text_Preview.Draw
           (Result.Overlay_Rectangles, Result.Overlay_Text, Layout.Width, Layout.Height,
            Area.X, QL.Content_Y, Area.Width, QL.Content_Height,
            Look.Text_Lines.Length, Line'Access,
            File_Name   => To_String (Look.Name),
            Scroll      => Look.Text_Scroll,
            Note        => (if Look.Text_Truncated then To_String (Localized ("quick_look.truncated")) else ""),
            Line_Height => Preview_Line_Height (Look, Line_Height),
            Show_Mark   => False,
            Matches     => Look.Matches,
            Current     => Look.Current_Match,
            Selected    => Look.Selected,
            Numbers     => Area.Numbers,
            First_Number => Look.First_Line,
            Kept        => Look.Text_Lines.Rows);
         if Look.Text_Zoom /= 100 then
            for Index in First .. Result.Overlay_Text.Last_Index loop
               Result.Overlay_Text (Index).Zoomed := True;
            end loop;
         end if;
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
              (Atlas_Colored
                 (Asset_Icon_Command
                    (Files.File_Types.Icon_Name (Look.Icon), QL.Content_X, QL.Content_Y, Icon_Size, Overlay => True),
                  Files.File_Types.Icon_Name (Look.Icon)));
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
                        when Open_Button | Print_Button => False,
                        when Full_Screen_Button => Look.Full_Screen,
                        when Full_Size_Button   => Look.Full_Size,
                        when Previous_Page_Button | Next_Page_Button => False),
                  Enabled  =>
                    (case Button is
                        when Print_Button         => Look.Printable,
                        when Previous_Page_Button => Look.Can_Turn_Back,
                        when Next_Page_Button     => Look.Can_Turn_On,
                        when others               => True),
                  Overlay  => not Own_Window);
            end if;
         end loop;
         --  Between the page buttons, the page shown and how many there are.
         if Look.Page_Count > 0 and then QL.Page_Label.Width > 0 then
            declare
               Label  : constant UString :=
                 To_Unbounded_String (Guikit.Display_Text.Count_Text (Look.Page, Look.Page_Count));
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

      --  A music file's sound bar, under its content.
      procedure Draw_Sound_Bar is separate;

      --  The bottom bar of a preview's own window, whose band is drawn as
      --  every window's (Draw_Window_Chrome): the file's size, and the zoom
      --  with its slider; an image at its own size is 1:1.
      procedure Draw_Preview_Bottom_Bar is
         Bar  : constant Preview_Bottom_Bar := Calculate_Preview_Bottom_Bar (Look, Layout.Width, Line_Height);

         procedure Add_Bar_Text (X, Text_W : Natural; Text : String; Color : Render_Color := Text_Color) is
         begin
            Add_Text (X, Bottom_Content_Y, Text_W, Bottom_Content_H, To_Unbounded_String (Text), Color, Fit => True);
            Add_Accessibility_Node
              (Role_Static_Text, X, Bottom_Content_Y, Text_W, Bottom_Content_H, To_Unbounded_String (Text));
         end Add_Bar_Text;
      begin
         if Bar.Size_Width > 0 then
            Add_Bar_Text (Bar.Size_X, Bar.Size_Width, Size_Text (Look.Size));
         end if;
         if Bar.Extent_Width > 0 then
            Add_Bar_Text (Bar.Extent_X, Bar.Extent_Width, To_String (Look.Extent));
         end if;
         if Bar.Filetype_Width > 0 then
            Add_Bar_Text (Bar.Filetype_X, Bar.Filetype_Width, To_String (Look.Filetype));
         end if;
         if Bar.Message_Width > 0 then
            Add_Bar_Text
              (Bar.Message_X, Bar.Message_Width, To_String (Look.Print_Message),
               (if Look.Print_Failed then Error_Text_Color else Text_Color));
         end if;
         if Bar.Slider.Width > 0 then
            Draw_Zoom_Slider
              (Bar.Slider, Look.Zoom_Shown, Preview_Zoom_Limits, "quick_look.zoom.label", "quick_look.zoom.tooltip");
            Add_Bar_Text
              (Bar.Zoom_X, Bar.Zoom_Width,
               (if Look.Full_Size then "1:1" else Digits_Text (Look.Zoom_Shown) & " %"));
         end if;
      end Draw_Preview_Bottom_Bar;

   begin
      --  The dialog description identifies the item being previewed and
      --  updates as keyboard navigation changes the selection.
      if Own_Window then
         --  The panel is the window below its toolbar, and has no frame.
         Result.Accessibility.Clear;
         if Has_Film then
            Add_Rect (QL.X, QL.Body_Y, QL.Width, QL.Height - (QL.Body_Y - QL.Y), Pane_Color);
            Result.Film := (Film.X, Film.Y, Film.Width, Film.Height);
         else
            Add_Overlay_Rect (QL.X, QL.Body_Y, QL.Width, QL.Height - (QL.Body_Y - QL.Y),
                              (if Look.Kind in Files.Quick_Look.Text_Content then Syntax_Background_Color
                               else Pane_Color));
         end if;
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
      if Own_Window then
         Draw_Preview_Bottom_Bar;
      end if;

      case Look.Kind is
         when Files.Quick_Look.Image_Content =>
            Draw_Image_Content;
         when Files.Quick_Look.Text_Content =>
            Draw_Text_Content;
         when Files.Quick_Look.Info_Content =>
            if not Has_Film then
               Draw_Info_Content;
            end if;
      end case;
      Draw_Sound_Bar;
   end Draw_Quick_Look;
