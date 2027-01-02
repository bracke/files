with Guikit.Mirroring;
with Guikit.Shared_Bytes;
with Guikit.Text_Preview;
with Ada.Strings.Unbounded;
with Files.Localization;
with Files.Rendering.Display_Text;
with Files.Rendering.Geometry;

package body Files.Rendering.Layouts.Dialogs is

   use Files.Rendering.Geometry;

   --  The width of a text button named by a message key.
   function Text_Button_Width (Label_Key : String; Line_Height : Positive) return Natural is
     (Guikit.Layout.Button_Width (Files.Localization.Text (Label_Key), Line_Height));

   --  A blocking dialog's three stacked bands -- a two-line message, a
   --  middle band (the apply-to-all row, a progress bar) and the button row
   --  -- centred in the window, as tall as it wants or as the window allows.
   type Band_Stack is record
      Y, Height                    : Natural := 0;
      Message_Y, Middle_Y, Button_Y : Natural := 0;
      Message_H, Middle_H, Button_H : Natural := 0;
   end record;

   --  Stack the bands: Gaps paddings of room (between and around the bands)
   --  when the window has it, each gap shrinking to share what is left over
   --  the bands' own heights, and the bands themselves shrinking when even
   --  those do not fit (the button row to a third of the height, the middle
   --  band to its share, Middle_Share, of what the buttons leave, the
   --  message to the rest). Gaps_Below_Middle gaps separate the middle band
   --  from the buttons.
   function Stack_Bands
     (Layout            : Layout_Metrics;
      Line_Height       : Positive;
      Desired_Middle_H  : Natural;
      Gaps              : Positive;
      Middle_Share      : Positive;
      Gaps_Below_Middle : Positive;
      Message_Lines     : Positive := 2) return Band_Stack
   is
      Pad               : constant Natural := Dialog_Padding (Line_Height);
      Desired_Message_H : constant Natural := Guikit.Layout.Saturating_Multiply (Line_Height, Message_Lines);
      Desired_Button_H  : constant Natural := Guikit.Layout.Button_Height (Line_Height);
      Base_Content_H    : constant Natural :=
        Guikit.Layout.Saturating_Add
          (Desired_Message_H,
           Guikit.Layout.Saturating_Add (Desired_Middle_H, Desired_Button_H));
      Desired_Height    : constant Natural :=
        Guikit.Layout.Saturating_Add (Guikit.Layout.Saturating_Multiply (Pad, Gaps), Base_Content_H);
      Height            : constant Natural := Natural'Min (Layout.Height, Desired_Height);
      Y                 : constant Natural := Centered (Layout.Height, Height);
      Fits              : constant Boolean := Height >= Base_Content_H;
      Gap               : constant Natural :=
        (if Height > Base_Content_H
         then Natural'Min (Pad, (Height - Base_Content_H) / Gaps)
         else 0);
      Button_H          : constant Natural :=
        (if Fits then Desired_Button_H else Natural'Min (Desired_Button_H, Height / 3));
      Middle_H          : constant Natural :=
        (if Fits then Desired_Middle_H else Natural'Min (Desired_Middle_H, (Height - Button_H) / Middle_Share));
      Message_H         : constant Natural :=
        (if Fits then Desired_Message_H else Height - Button_H - Middle_H);
      Message_Y         : constant Natural := Guikit.Layout.Saturating_Add (Y, Gap);
      Middle_Y          : constant Natural :=
        Guikit.Layout.Saturating_Add (Message_Y, Guikit.Layout.Saturating_Add (Message_H, Gap));
      Button_Y          : constant Natural :=
        Guikit.Layout.Saturating_Add
          (Middle_Y,
           Guikit.Layout.Saturating_Add (Middle_H, Guikit.Layout.Saturating_Multiply (Gap, Gaps_Below_Middle)));
   begin
      return
        (Y         => Y,
         Height    => Height,
         Message_Y => Message_Y,
         Middle_Y  => Middle_Y,
         Button_Y  => Button_Y,
         Message_H => Message_H,
         Middle_H  => Middle_H,
         Button_H  => Button_H);
   end Stack_Bands;

   procedure Titled_Panel_Title
     (Panel_X, Panel_Y, Panel_W : Natural;
      Line_Height               : Positive;
      Title_X, Title_Y, Title_W : out Natural)
 is separate;

   procedure Slider_Track
     (Slider      : Preview_Button_Box;
      Line_Height : Positive;
      Value, Most : Natural;
      Track_X     : out Natural;
      Track_Width : out Natural;
      Knob_X      : out Natural)
   is
      --  Room beside the track for half the knob.
      Inset : constant Natural := Natural'Min (Guikit.Layout.Scaled (6, Line_Height), Slider.Width / 2);
   begin
      Track_X := Guikit.Layout.Saturating_Add (Slider.X, Inset);
      Track_Width := Slider.Width - 2 * Inset;
      Knob_X :=
        (if Most = 0 then Track_X
         else Guikit.Layout.Saturating_Add
           (Track_X, Bounded_Product_Divide (Track_Width, Natural'Min (Value, Most), Most)));
   end Slider_Track;

   function Slider_Value_At
     (X           : Integer;
      Slider      : Preview_Button_Box;
      Line_Height : Positive;
      Most        : Natural)
      return Natural
   is
      Track_X, Track_Width, Knob_X : Natural;
   begin
      Slider_Track (Slider, Line_Height, 0, Most, Track_X, Track_Width, Knob_X);
      if Track_Width = 0 or else X <= Track_X then
         return 0;
      end if;
      return Bounded_Product_Divide (Most, Natural'Min (X - Track_X, Track_Width), Track_Width);
   end Slider_Value_At;

   --  The sound bar in the Width x Height pixels at X, Y.
   function Calculate_Sound_Bar
     (X, Y, Width, Height : Natural; Line_Height : Positive; Switch : Files.Sound_Types.Sound_Switch)
      return Sound_Bar_Layout is separate;

   function Calculate_Quick_Look_Layout
     (Layout      : Layout_Metrics;
      Line_Height : Positive;
      Whole       : Boolean;
      Sound       : Boolean;
      Switch      : Files.Sound_Types.Sound_Switch := Files.Sound_Types.No_Switch)
      return Quick_Look_Layout
   is separate;

   function Calculate_Label_Picker_Layout
     (Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Label_Picker_Layout
   is separate;

   function Calculate_Print_Dialog_Layout
     (Layout : Layout_Metrics; Line_Height : Positive) return Print_Dialog_Layout is separate;

   function Print_Button_At
     (Place : Print_Dialog_Layout; X, Y : Natural) return Files.Print_Types.Print_Button_Kind
   is
      function Within (Box : Preview_Button_Box) return Boolean is
        (X in Box.X .. Box.X + Box.Width - 1 and then Y in Box.Y .. Box.Y + Box.Height - 1);
   begin
      if Within (Place.Print) then
         return Files.Print_Types.Print_Now;
      elsif Within (Place.Cancel) then
         return Files.Print_Types.Print_Cancel;
      end if;
      for Row in Files.Print_Types.Print_Row loop
         if Within (Place.Rows (Row).Back) or else Within (Place.Rows (Row).Forward) then
            return Files.Print_Types.Step_Button (Row, Forward => Within (Place.Rows (Row).Forward));
         end if;
      end loop;
      return Files.Print_Types.No_Print_Button;
   end Print_Button_At;

   function Calculate_Root_Path_Layout
     (Snapshot : View_Snapshot;
      Layout   : Root_Selector_Layout)
      return Root_Path_Layout_Vectors.Vector
 is separate;

   function Calculate_Conflict_Dialog_Layout
     (Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Conflict_Dialog_Layout
 is separate;

   function Calculate_Paste_Progress_Layout
     (Layout      : Layout_Metrics;
      Line_Height : Positive;
      Amounts     : Boolean := False)
      return Paste_Progress_Layout
   is separate;

   function Calculate_Preview_Bottom_Bar
     (Look : Quick_Look_Snapshot; Width : Natural; Line_Height : Positive) return Preview_Bottom_Bar
   is
      Pad      : constant Natural := Status_Field_Padding (Line_Height);
      Cell_W   : constant Natural := Guikit.Layout.Caret_Advance_Width (Line_Height);
      Slider_W : constant Natural := Zoom_Slider_Width (Line_Height);
      --  Room for "800 %", and for a size such as "1023,9 MB" beside it.
      Zoom_W   : constant Natural := Guikit.Layout.Saturating_Multiply (Cell_W, 5);
      Size_W   : constant Natural := Guikit.Layout.Saturating_Multiply (Cell_W, 10);
      Pads     : constant Natural := Guikit.Layout.Saturating_Multiply (Pad, 2);
      Right_W  : constant Natural :=
        Guikit.Layout.Saturating_Add (Slider_W, Guikit.Layout.Saturating_Add (Zoom_W, Pads));
      Zooms    : constant Boolean :=
        Files.Quick_Look."/=" (Look.Kind, Files.Quick_Look.Info_Content)
        and then Width >= Guikit.Layout.Saturating_Add (Right_W, Guikit.Layout.Saturating_Add (Size_W, Pads));
      Left_W   : constant Natural := (if Zooms then Width - Right_W else Width);
      Field_End : constant Natural := (if Left_W > Pad then Left_W - Pad else 0);

      function Text_Width (Text : String) return Natural is (Guikit.Layout.Label_Pixel_Width (Text, Cell_W));

      Message_W : constant Natural := Text_Width (Ada.Strings.Unbounded.To_String (Look.Print_Message));
      Bar       : Preview_Bottom_Bar;
      Next_X    : Natural := Pad;

      --  Place the next field if it fits before Limit.
      procedure Place (Field_W, Limit : Natural; X, Field_Width : out Natural) is
         Fits : constant Boolean := Field_W > 0 and then Guikit.Layout.Saturating_Add (Next_X, Field_W) <= Limit;
      begin
         X := (if Fits then Next_X else 0);
         Field_Width := (if Fits then Field_W else 0);
         if Fits then
            Next_X := Next_X + Field_W + Pads;
         end if;
      end Place;

      --  Where the fields before a message end, to leave it its room.
      Kept_For_Message : constant Natural := (if Message_W > 0 then Message_W + Pads else 0);
      Fields_End       : constant Natural := (if Field_End > Kept_For_Message then Field_End - Kept_For_Message else 0);
   begin
      if Zooms then
         Bar.Slider := (X => Left_W, Width => Slider_W);
         Bar.Zoom_X := Left_W + Slider_W + Pad;
         Bar.Zoom_Width := Zoom_W;
      end if;
      if Look.Size_Available then
         Place (Text_Width (Files.Rendering.Display_Text.Size_Text (Look.Size)), Field_End, Bar.Size_X, Bar.Size_Width);
      end if;
      Place (Text_Width (Ada.Strings.Unbounded.To_String (Look.Extent)), Fields_End, Bar.Extent_X, Bar.Extent_Width);
      Place
        (Text_Width (Ada.Strings.Unbounded.To_String (Look.Filetype)), Fields_End, Bar.Filetype_X, Bar.Filetype_Width);
      if Message_W > 0 and then Field_End > Next_X then
         --  Shortened where it is longer than the bar.
         Bar.Message_X := Next_X;
         Bar.Message_Width := Natural'Min (Message_W, Field_End - Next_X);
      end if;
      return Bar;
   end Calculate_Preview_Bottom_Bar;

   function Preview_Text_Area
     (Look        : Quick_Look_Snapshot;
      Panel       : Quick_Look_Layout;
      Line_Height : Positive)
      return Preview_Text_Box
   is
      Numbers : constant Natural :=
        (if not Look.Numbered then 0
         else Guikit.Text_Preview.Numbers_Width
                (Look.First_Line - 1 + Look.Text_Lines.Length, Panel.Content_Width,
                 Preview_Line_Height (Look, Line_Height)));
   begin
      return
        (X       => Guikit.Layout.Saturating_Add (Panel.Content_X, Numbers),
         Width   => Panel.Content_Width - Numbers,
         Numbers => Numbers);
   end Preview_Text_Area;

   function Preview_Unit_At
     (Look        : Quick_Look_Snapshot;
      Panel       : Quick_Look_Layout;
      X           : Natural;
      Line_Height : Positive)
      return Files.Quick_Look.Selection_Unit
   is
      use type Files.Quick_Look.Content_Kind;
      Area : constant Preview_Text_Box := Preview_Text_Area (Look, Panel, Line_Height);
   begin
      return
        (if Look.Kind = Files.Quick_Look.Text_Content and then Area.Numbers > 0 and then X < Area.X
         then Files.Quick_Look.By_Line else Files.Quick_Look.By_Character);
   end Preview_Unit_At;

   function Quick_Look_Max_Scroll
     (Look        : Quick_Look_Snapshot;
      Panel       : Quick_Look_Layout;
      Line_Height : Positive)
      return Natural
   is
      Row_Height : constant Positive := Preview_Line_Height (Look, Line_Height);

      function Line (Index : Positive) return String is
        (Ada.Strings.Unbounded.To_String (Look.Text_Lines (Index)));
   begin
      return Guikit.Text_Preview.Max_Scroll
        (Guikit.Text_Preview.Row_Count
           (Look.Text_Lines.Length, Line'Access,
            Preview_Text_Area (Look, Panel, Line_Height).Width, Row_Height, Look.Text_Lines.Rows),
         Look.Text_Truncated, Panel.Content_Height, Row_Height);
   end Quick_Look_Max_Scroll;

   --  Room for a count such as 123/4567.
   Match_Count_Cells : constant := 9;

   function Match_Count_Width (Line_Height : Positive) return Natural is
     (Guikit.Layout.Saturating_Multiply (Guikit.Layout.Caret_Advance_Width (Line_Height), Match_Count_Cells));

   --  The width of a button beside the search field.
   function Pattern_Button_Width (Which : Files.Search_Bar.Pattern_Control; Line_Height : Positive) return Natural is
     (Guikit.Layout.Button_Width (Files.Search_Bar.Pattern_Caption (Which), Line_Height));

   function Preview_Pattern_Buttons (Window_Width : Natural; Line_Height : Positive) return Pattern_Button_Boxes is
      Margin : constant Natural := Guikit.Layout.Toolbar_Field_Margin (Line_Height);
      Box_H  : constant Natural := Guikit.Layout.Button_Height (Line_Height);
      Bar_H  : constant Natural := Toolbar_Height (Line_Height);
      Field  : constant Field_Text_Region := Preview_Search_Region (Window_Width, Line_Height);
      Next_X : Natural :=
        Guikit.Layout.Saturating_Add (Guikit.Layout.Saturating_Add (Field.Field_X, Field.Field_Width), Margin);
   begin
      return Result : Pattern_Button_Boxes do
         if Field.Field_Width > 0 then
            for Which in Result'Range loop
               Result (Which) :=
                 (X      => Next_X,
                  Y      => Natural'Max (0, Bar_H - Box_H) / 2,
                  Width  => Pattern_Button_Width (Which, Line_Height),
                  Height => Box_H);
               Next_X :=
                 Guikit.Layout.Saturating_Add
                   (Guikit.Layout.Saturating_Add (Next_X, Result (Which).Width), Margin);
            end loop;
         end if;
      end return;
   end Preview_Pattern_Buttons;

   function Preview_Search_Region (Window_Width : Natural; Line_Height : Positive) return Field_Text_Region is
      Toolbar : constant Guikit.Layout.Toolbar_Layout :=
        Guikit.Layout.Calculate_Toolbar_Layout (Window_Width, Line_Height);
      Margin  : constant Natural := Guikit.Layout.Toolbar_Field_Margin (Line_Height);
      --  The buttons at its end are the section's too.
      Section : constant Natural := Guikit.Layout.Filter_Input_Field_Width (Toolbar, 0, Line_Height);
      Buttons : constant Natural :=
        Guikit.Layout.Saturating_Add
          (Guikit.Layout.Saturating_Add
             (Pattern_Button_Width (Files.Search_Bar.Pattern_Switch, Line_Height),
              Pattern_Button_Width (Files.Search_Bar.Pattern_Helper, Line_Height)),
           Guikit.Layout.Saturating_Multiply (Margin, 2));
      --  It keeps its width where a window has its path bar: the field begins
      --  so much further left.
      Moved   : constant Natural := Natural'Min (Buttons, Toolbar.Middle_Width);
      Field_X : constant Natural := Natural'Max (0, Guikit.Layout.Filter_Input_Field_X (Toolbar) - Moved);
      Region  : Field_Text_Region :=
        (X           => Guikit.Layout.Saturating_Add (Field_X, Field_Padding (Line_Height)),
         Width       => 0,
         Field_X     => Field_X,
         Field_Width => (if Section > Buttons - Moved then Section - (Buttons - Moved) else 0));
      Taken   : constant Natural :=
        Guikit.Layout.Saturating_Add
          (Guikit.Layout.Saturating_Multiply (Field_Padding (Line_Height), 2), Match_Count_Width (Line_Height));
   begin
      Region.Width := (if Region.Field_Width > Taken then Region.Field_Width - Taken else 0);
      if Region.Width = 0 then
         return (others => <>);
      end if;
      return Region;
   end Preview_Search_Region;

   function Current_Match_Row
     (Look : Quick_Look_Snapshot; Panel : Quick_Look_Layout; Line_Height : Positive) return Natural
   is
      function Line (Index : Positive) return String is
        (Ada.Strings.Unbounded.To_String (Look.Text_Lines (Index)));
   begin
      if Look.Current_Match not in 1 .. Natural (Look.Matches.Length) then
         return 0;
      end if;
      return Guikit.Text_Preview.Row_Of
        (Look.Text_Lines.Length, Line'Access, Preview_Text_Area (Look, Panel, Line_Height).Width,
         Look.Matches (Look.Current_Match), Preview_Line_Height (Look, Line_Height), Look.Text_Lines.Rows);
   end Current_Match_Row;

   function Has_Preview_Button (Look : Quick_Look_Snapshot; Button : Preview_Button) return Boolean is
     (case Button is
         when Open_Button | Print_Button | Full_Screen_Button => True,
         when Full_Size_Button                        =>
           Files.Quick_Look."=" (Look.Kind, Files.Quick_Look.Image_Content),
         when Previous_Page_Button | Next_Page_Button =>
           Look.Page_Count > 0 or else Look.Can_Turn_Back or else Look.Can_Turn_On);

   function Preview_Scrollbar_Width (Layout : Layout_Metrics) return Natural is (Scrollbar_Width (Layout));

   function Preview_Film_Place (Look : Quick_Look_Snapshot; Panel : Quick_Look_Layout) return Preview_Image_Box is
      W : constant Natural := Look.Film_Width;
      H : constant Natural := Look.Film_Height;
   begin
      if W = 0 or else H = 0 then
         return (others => <>);
      end if;
      declare
         By_Height : constant Boolean :=
           Guikit.Layout.Saturating_Multiply (W, Panel.Content_Height)
           <= Guikit.Layout.Saturating_Multiply (H, Panel.Content_Width);
         Draw_W    : constant Natural :=
           (if By_Height then Guikit.Layout.Saturating_Multiply (W, Panel.Content_Height) / H
            else Panel.Content_Width);
         Draw_H    : constant Natural :=
           (if By_Height then Panel.Content_Height
            else Guikit.Layout.Saturating_Multiply (H, Panel.Content_Width) / W);
      begin
         return
           (X      => Guikit.Layout.Saturating_Add (Panel.Content_X, Centered (Panel.Content_Width, Draw_W)),
            Y      => Guikit.Layout.Saturating_Add (Panel.Content_Y, Centered (Panel.Content_Height, Draw_H)),
            Width  => Draw_W,
            Height => Draw_H);
      end;
   end Preview_Film_Place;

   function Preview_Image_Place
     (Look : Quick_Look_Snapshot; Panel : Quick_Look_Layout; Layout : Layout_Metrics) return Preview_Image_Box
   is
      IW    : constant Natural := Look.Image_Width;
      IH    : constant Natural := Look.Image_Height;
      CW    : constant Natural := Panel.Content_Width;
      Box_H : constant Natural := Natural'Max (0, Panel.Content_Height - Preview_Scrollbar_Width (Layout));
   begin
      if IW = 0 or else IH = 0 or else Guikit.Shared_Bytes.Is_Empty (Look.Image_Pixels) then
         return (others => <>);
      elsif Look.Full_Width > 0 then
         return
           (X      => Guikit.Layout.Saturating_Add (Panel.Content_X, Centered (CW, IW)),
            Y      => Guikit.Layout.Saturating_Add (Panel.Content_Y, Centered (Box_H, IH)),
            Width  => IW,
            Height => IH);
      end if;
      declare
         --  Clear of the scroll bar there is once it is zoomed in, as the
         --  box the zoom goes by is.
         CH           : constant Natural := Box_H;
         Height_Bound : constant Boolean :=
           Guikit.Layout.Saturating_Multiply (IW, CH) <= Guikit.Layout.Saturating_Multiply (IH, CW);
         Fit_W  : constant Natural :=
           (if Height_Bound then Guikit.Layout.Saturating_Multiply (IW, CH) / IH else CW);
         Fit_H  : constant Natural :=
           (if Height_Bound then CH else Guikit.Layout.Saturating_Multiply (IH, CW) / IW);
         --  Zoomed out, that much smaller; zoomed in, the pixels are not here
         --  yet.
         Shrink : constant Positive := Natural'Min (100, Look.Zoom);
         Zoom_W : constant Natural := Guikit.Layout.Saturating_Multiply (Fit_W, Shrink) / 100;
         Zoom_H : constant Natural := Guikit.Layout.Saturating_Multiply (Fit_H, Shrink) / 100;
         --  A document's page is drawn as large as it is to be shown: scaled
         --  only until it is drawn anew for another box or zoom.
         As_Is  : constant Boolean :=
           Look.Drawn_To_Size and then IW <= CW and then IH <= CH;
         Draw_W : constant Natural := (if As_Is then IW else Zoom_W);
         Draw_H : constant Natural := (if As_Is then IH else Zoom_H);
      begin
         return
           (X      => Guikit.Layout.Saturating_Add (Panel.Content_X, Centered (CW, Draw_W)),
            Y      => Guikit.Layout.Saturating_Add (Panel.Content_Y, Centered (Panel.Content_Height, Draw_H)),
            Width  => Draw_W,
            Height => Draw_H);
      end;
   end Preview_Image_Place;

   function Preview_Spot_At
     (Look        : Quick_Look_Snapshot;
      Panel       : Quick_Look_Layout;
      Layout      : Layout_Metrics;
      X, Y        : Natural;
      Line_Height : Positive)
      return Files.Quick_Look.Text_Spot
   is
      use type Files.Quick_Look.Content_Kind;

      function Line (Index : Positive) return String is
        (Ada.Strings.Unbounded.To_String (Look.Text_Lines (Index)));

      --  A pixel of a page's side of Length pixels, as parts of the whole.
      function Part (Pixel : Integer; Length : Positive) return Natural is
        (Natural
           (Long_Long_Integer (Integer'Max (0, Integer'Min (Length, Pixel)))
            * Long_Long_Integer (Files.Quick_Look.Page_Whole) / Long_Long_Integer (Length)));

      Box  : Preview_Image_Box;
      Area : constant Preview_Text_Box := Preview_Text_Area (Look, Panel, Line_Height);
   begin
      if Look.Kind = Files.Quick_Look.Text_Content then
         return
           (Place  =>
              Guikit.Text_Preview.Place_At
                (Look.Text_Lines.Length, Line'Access, Ada.Strings.Unbounded.To_String (Look.Name),
                 X           => X - Area.X,
                 Y           => Y - Panel.Content_Y,
                 Width       => Area.Width,
                 Height      => Panel.Content_Height,
                 Scroll      => Look.Text_Scroll,
                 Has_Note    => Look.Text_Truncated,
                 Line_Height => Preview_Line_Height (Look, Line_Height),
                 Kept        => Look.Text_Lines.Rows),
            others => <>);
      end if;
      Box := Preview_Image_Place (Look, Panel, Layout);
      if Box.Width = 0 or else Box.Height = 0 then
         return (others => <>);
      end if;
      declare
         --  A mirrored frame places the page from the right, but does not
         --  turn it round.
         Across : constant Integer :=
           (if Guikit.Mirroring.Mirrored_Layout then Box.X + Box.Width - X else X - Box.X);
         Down   : constant Integer := Y - Box.Y;
      begin
         return
           (Page_X => (if Look.Full_Width > 0 then Part (Look.Scroll_X + Across, Look.Full_Width)
                       else Part (Across, Box.Width)),
            Page_Y => (if Look.Full_Height > 0 then Part (Look.Scroll_Y + Down, Look.Full_Height)
                       else Part (Down, Box.Height)),
            others => <>);
      end;
   end Preview_Spot_At;

   function Preview_Column (Panel : Quick_Look_Layout; X : Natural) return Integer is
     (if Guikit.Mirroring.Mirrored_Layout then Panel.Content_X + Panel.Content_Width - 1 - X else X - Panel.Content_X);

   function Calculate_Preview_Bars
     (Look        : Quick_Look_Snapshot;
      Panel       : Quick_Look_Layout;
      Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Preview_Bars
   is
      Bar    : constant Natural := Scrollbar_Width (Layout);
      --  The bars run along the panel's own edges, as every panel's do: the
      --  padding is the content's.
      Right  : constant Natural := Guikit.Layout.Saturating_Add (Panel.X, Panel.Width);
      Bottom : constant Natural := Guikit.Layout.Saturating_Add (Panel.Y, Panel.Height);
      Result : Preview_Bars;

      --  From From to the edge To, less the room Kept there for the other bar.
      function Track (From, To : Natural; Kept : Natural := 0) return Natural is
        (Natural'Max (0, To - From - Kept));

      function One (Shown, Total, Position, Track : Natural) return Preview_Bar is
         Thumb : constant Guikit.Layout.Scrollbar_Thumb :=
           Guikit.Layout.Calculate_Scrollbar_Thumb
             (Track_Length    => Track,
              Visible_Amount  => Shown,
              Total_Amount    => Total,
              Scroll_Position => Position,
              Max_Scroll      => Total - Shown,
              Min_Length      => Guikit.Layout.Scrollbar_Min_Thumb (Line_Height));
      begin
         return
           (Visible      => Thumb.Length > 0,
            Track_Length => Track,
            Thickness    => Bar,
            Thumb_Offset => Thumb.Offset,
            Thumb_Length => Thumb.Length,
            Maximum      => Total - Shown,
            Of_Text      => False,
            Turned       => False,
            others       => 0);
      end One;
   begin
      if Files.Quick_Look."=" (Look.Kind, Files.Quick_Look.Text_Content) then
         declare
            Rows    : constant Natural := Quick_Look_Text_Rows (Look, Panel, Line_Height);
            Maximum : constant Natural := Quick_Look_Max_Scroll (Look, Panel, Line_Height);
         begin
            if Maximum > 0 and then Rows > 0 then
               Result.Down :=
                 One (Rows, Rows + Maximum, Natural'Min (Look.Text_Scroll, Maximum),
                      Track (Panel.Body_Y, Bottom));
               Result.Down.Of_Text := True;
               Result.Down.Track_X := Track (0, Right, Kept => Bar);
               Result.Down.Track_Y := Panel.Body_Y;
               Result.Down.Visible := Result.Down.Visible and then Bar > 0;
            end if;
         end;
         return Result;
      end if;
      if Bar = 0 or else Look.Full_Width = 0 or else Look.Image_Width = 0 or else Look.Image_Height = 0 then
         return Result;
      end if;
      if Look.Full_Height > Look.Image_Height then
         Result.Down := One
           (Look.Image_Height, Look.Full_Height, Look.Scroll_Y,
            Track (Panel.Body_Y, Bottom, Kept => (if Look.Full_Width > Look.Image_Width then Bar else 0)));
         Result.Down.Track_X := Track (0, Right, Kept => Bar);
         Result.Down.Track_Y := Panel.Body_Y;
      end if;
      if Look.Full_Width > Look.Image_Width then
         --  A mirrored frame turns the bar round but not the image, whose
         --  left edge stays on the left: its thumb is placed from the end.
         Result.Across := One
           (Look.Image_Width, Look.Full_Width,
            (if Guikit.Mirroring.Mirrored_Layout
             then Natural'Max (0, Look.Full_Width - Look.Image_Width - Look.Scroll_X)
             else Look.Scroll_X),
            Track (Panel.X, Right, Kept => (if Look.Full_Height > Look.Image_Height then Bar else 0)));
         Result.Across.Turned := Guikit.Mirroring.Mirrored_Layout;
         Result.Across.Track_X := Panel.X;
         Result.Across.Track_Y := Track (0, Bottom, Kept => Bar);
      end if;
      return Result;
   end Calculate_Preview_Bars;

end Files.Rendering.Layouts.Dialogs;
