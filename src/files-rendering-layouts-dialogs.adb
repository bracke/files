with Guikit.Text_Preview;
with Ada.Strings.Unbounded;
with Files.Localization;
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
      Gaps_Below_Middle : Positive) return Band_Stack
   is
      Pad               : constant Natural := Dialog_Padding (Line_Height);
      Desired_Message_H : constant Natural := Guikit.Layout.Saturating_Multiply (Line_Height, 2);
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

   function Calculate_Quick_Look_Layout
     (Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Quick_Look_Layout
   is separate;

   function Calculate_Label_Picker_Layout
     (Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Label_Picker_Layout
   is separate;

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
      Line_Height : Positive)
      return Paste_Progress_Layout
   is separate;

   function Quick_Look_Max_Scroll
     (Look        : Quick_Look_Snapshot;
      Panel       : Quick_Look_Layout;
      Line_Height : Positive)
      return Natural
   is
      function Line (Index : Positive) return String is
        (Ada.Strings.Unbounded.To_String (Look.Text_Lines (Index)));
   begin
      return Guikit.Text_Preview.Max_Scroll
        (Natural
           (Guikit.Text_Preview.Wrap
              (Natural (Look.Text_Lines.Length), Line'Access, Panel.Content_Width, Line_Height).Length),
         Look.Text_Truncated, Panel.Content_Height, Line_Height);
   end Quick_Look_Max_Scroll;

   --  Room for a count such as 123/4567.
   Match_Count_Cells : constant := 9;

   function Match_Count_Width (Line_Height : Positive) return Natural is
     (Guikit.Layout.Saturating_Multiply (Guikit.Layout.Caret_Advance_Width (Line_Height), Match_Count_Cells));

   function Preview_Search_Region (Window_Width : Natural; Line_Height : Positive) return Field_Text_Region is
      Toolbar : constant Guikit.Layout.Toolbar_Layout :=
        Guikit.Layout.Calculate_Toolbar_Layout (Window_Width, Line_Height);
      Chip    : constant Guikit.Layout.Scope_Chip_Region := Scope_Chip_Region (Toolbar, 0, Line_Height);
      Region  : Field_Text_Region := Filter_Field_Text_Region (Toolbar, Line_Height);
      Taken   : constant Natural :=
        Guikit.Layout.Saturating_Add
          (Guikit.Layout.Saturating_Multiply (Field_Padding (Line_Height), 2), Match_Count_Width (Line_Height));
   begin
      if Chip.Visible then
         Region.Field_Width := Chip.X + Chip.Width - Region.Field_X;
      end if;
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
        (Guikit.Text_Preview.Wrap
           (Natural (Look.Text_Lines.Length), Line'Access, Panel.Content_Width, Line_Height),
         Look.Matches (Look.Current_Match));
   end Current_Match_Row;

   function Has_Preview_Button (Look : Quick_Look_Snapshot; Button : Preview_Button) return Boolean is
     (case Button is
         when Open_Button | Full_Screen_Button        => True,
         when Full_Size_Button                        =>
           Files.Quick_Look."=" (Look.Kind, Files.Quick_Look.Image_Content),
         when Previous_Page_Button | Next_Page_Button => Look.Page_Count > 0);

   function Preview_Scrollbar_Width (Layout : Layout_Metrics) return Natural is (Scrollbar_Width (Layout));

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
            others       => 0);
      end One;
   begin
      if Files.Quick_Look."=" (Look.Kind, Files.Quick_Look.Text_Content) then
         declare
            Rows    : constant Natural := Quick_Look_Text_Rows (Panel, Line_Height);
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
         Result.Across := One
           (Look.Image_Width, Look.Full_Width, Look.Scroll_X,
            Track (Panel.X, Right, Kept => (if Look.Full_Height > Look.Image_Height then Bar else 0)));
         Result.Across.Track_X := Panel.X;
         Result.Across.Track_Y := Track (0, Bottom, Kept => Bar);
      end if;
      return Result;
   end Calculate_Preview_Bars;

end Files.Rendering.Layouts.Dialogs;
