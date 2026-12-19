with Guikit.Code_Highlight;
with Guikit.Utf8;
separate (Files.Rendering.Build_Frame_Commands.Draw_Popups)
   --  The Quick Look panel, drawn from its own part of the snapshot.
   procedure Draw_Quick_Look (Look : Quick_Look_Snapshot) is
      QL      : constant Quick_Look_Layout := Calculate_Quick_Look_Layout (Layout, Line_Height);
      --  The panel's padding, which also spaces the info content's icon.
      Margin  : constant Natural := Titled_Panel_Padding (Line_Height);

      --  An image: the decoded pixels fitted to the content box, or a note
      --  that there is nothing to show.
      procedure Draw_Image_Content is
      begin
         if not Guikit.Shared_Bytes.Is_Empty (Look.Image_Pixels)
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
               Draw_W : constant Natural :=
                 (if Height_Bound then Guikit.Layout.Saturating_Multiply (IW, CH) / IH else CW);
               Draw_H : constant Natural :=
                 (if Height_Bound then CH else Guikit.Layout.Saturating_Multiply (IH, CW) / IW);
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
      --  Text: the wrapped rows from the scroll offset on, coloured as the
      --  source the file's name says it is, the note that the file goes on
      --  past the preview as the row after the last line, and a thumb at the
      --  side when there is more than the panel shows.
      procedure Draw_Text_Content is
         package CH renames Guikit.Code_Highlight;
         use type CH.Language;
         use type CH.Token_Kind;
         Rows         : constant Natural := Quick_Look_Text_Rows (QL, Line_Height);
         --  A line wider than the panel continues on the next row.
         Wrapped      : constant Quick_Look_Row_Vectors.Vector :=
           Quick_Look_Wrapped_Rows (Look, QL, Line_Height);
         Source_Lines : constant Natural := Natural (Wrapped.Length);
         Total        : constant Natural := Source_Lines + (if Look.Text_Truncated then 1 else 0);
         Max_Scroll   : constant Natural := (if Total > Rows then Total - Rows else 0);
         First        : constant Natural := Natural'Min (Look.Text_Scroll, Max_Scroll);
         Bar_W        : constant Natural := Guikit.Layout.Scaled (4, Line_Height);
         Text_W       : constant Natural := Quick_Look_Text_Width (QL, Line_Height);
         Cell_W       : constant Positive := Guikit.Layout.Caret_Advance_Width (Line_Height);
         Lang         : constant CH.Language :=
           CH.Language_Of
             (To_String (Look.Name),
              (if Look.Text_Lines.Is_Empty then "" else To_String (Look.Text_Lines.First_Element)));
         --  What the lines above the one being drawn left open.
         State        : CH.Line_State := CH.Normal;
         Classified   : Natural := 0;

         function Color_Of (Kind : CH.Token_Kind) return Render_Color is
           (case Kind is
               when CH.Plain        => Text_Color,
               when CH.Keyword      => Accent_Blue_Color,
               when CH.Comment      => Muted_Text_Color,
               when CH.Text_Literal => Accent_Green_Color,
               when CH.Number       => Accent_Orange_Color,
               when CH.Tag          => Accent_Purple_Color);

         --  One row: the parts of its line's runs that fall in it, each in
         --  its colour at the cell it starts in.
         procedure Draw_Row (Row : Quick_Look_Row; Row_Y : Natural) is
            Line     : constant String := To_String (Look.Text_Lines (Row.Line));
            Row_Last : constant Natural := Row.First + Length (Row.Text) - 1;
            Before   : CH.Line_State;

            procedure Visit (Run_First, Run_Last : Positive; Kind : CH.Token_Kind) is
               From : constant Natural := Natural'Max (Run_First, Row.First);
               To   : constant Natural := Natural'Min (Run_Last, Row_Last);
            begin
               if From <= To and then (for some C of Line (From .. To) => C /= ' ') then
                  Add_Overlay_Text
                    (QL.Content_X
                     + Guikit.Utf8.Display_Units (Line (Row.First .. From - 1)) * Cell_W,
                     Row_Y, Guikit.Utf8.Display_Units (Line (From .. To)) * Cell_W, Line_Height,
                     To_Unbounded_String (Line (From .. To)), Color_Of (Kind),
                     Italic => Kind = CH.Comment);
               end if;
            end Visit;

            procedure Skip (Run_First, Run_Last : Positive; Kind : CH.Token_Kind) is null;
         begin
            --  The lines above, once each, for what they leave open.
            while Classified < Row.Line - 1 loop
               Classified := Classified + 1;
               CH.Classify_Line (Lang, To_String (Look.Text_Lines (Classified)), State, Skip'Access);
            end loop;
            --  A line's later rows start from what was open at its start.
            Before := State;
            CH.Classify_Line (Lang, Line, Before, Visit'Access);
         end Draw_Row;
      begin
         for Row in 1 .. Natural'Min (Rows, Total - First) loop
            declare
               Row_Y : constant Natural :=
                 Guikit.Layout.Saturating_Add
                   (QL.Content_Y, Guikit.Layout.Saturating_Multiply (Row - 1, Line_Height));
            begin
               if First + Row > Source_Lines then
                  Add_Overlay_Text
                    (QL.Content_X, Row_Y, Text_W, Line_Height,
                     Localized ("quick_look.truncated"), Muted_Text_Color, Italic => True);
               elsif Lang = CH.Plain_Text then
                  Add_Overlay_Text
                    (QL.Content_X, Row_Y, Text_W, Line_Height, Wrapped.Element (First + Row).Text,
                     Fit => True);
               else
                  Draw_Row (Wrapped.Element (First + Row), Row_Y);
               end if;
            end;
         end loop;
         if Max_Scroll > 0 and then Rows > 0 then
            declare
               Track_H : constant Natural := Rows * Line_Height;
               Thumb_H : constant Natural :=
                 Natural'Max (Line_Height, Guikit.Layout.Saturating_Multiply (Track_H, Rows) / Total);
               Thumb_Y : constant Natural :=
                 Guikit.Layout.Saturating_Multiply (Track_H - Natural'Min (Track_H, Thumb_H), First) / Max_Scroll;
            begin
               Add_Overlay_Rect
                 (QL.Content_X + QL.Content_Width - Bar_W, QL.Content_Y + Thumb_Y, Bar_W,
                  Natural'Min (Thumb_H, Track_H), Accent_Gray_Color);
            end;
         end if;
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

      case Look.Kind is
         when Files.Quick_Look.Image_Content =>
            Draw_Image_Content;
         when Files.Quick_Look.Text_Content =>
            Draw_Text_Content;
         when Files.Quick_Look.Info_Content =>
            Draw_Info_Content;
      end case;
   end Draw_Quick_Look;
