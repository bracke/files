with Guikit.Utf8;
with Files.Rendering.Geometry;

package body Files.Rendering.Layouts.Dialogs is

   use Files.Rendering.Geometry;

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
      Desired_Button_H  : constant Natural := Guikit.Layout.Saturating_Add (Line_Height, Pad);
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

   function Quick_Look_Text_Width
     (Panel       : Quick_Look_Layout;
      Line_Height : Positive)
      return Natural
   is
      Kept : constant Natural := 2 * Guikit.Layout.Scaled (4, Line_Height);
   begin
      return (if Panel.Content_Width > Kept then Panel.Content_Width - Kept else Panel.Content_Width);
   end Quick_Look_Text_Width;

   function Quick_Look_Wrapped_Rows
     (Look        : Quick_Look_Snapshot;
      Panel       : Quick_Look_Layout;
      Line_Height : Positive)
      return Quick_Look_Row_Vectors.Vector
   is
      use Ada.Strings.Unbounded;
      Columns : constant Positive :=
        Natural'Max
          (1, Quick_Look_Text_Width (Panel, Line_Height) / Guikit.Layout.Caret_Advance_Width (Line_Height));
      Rows    : Quick_Look_Row_Vectors.Vector;
      Number  : Natural := 0;
   begin
      for Line of Look.Text_Lines loop
         Number := Number + 1;
         declare
            Text : constant String := To_String (Line);
            From : Positive := Text'First;
         begin
            if Text'Length = 0 then
               Rows.Append (Quick_Look_Row'(Text => Null_Unbounded_String, Line => Number, First => 1));
            end if;
            while From <= Text'Last loop
               declare
                  Fits : constant String := Guikit.Utf8.Prefix_By_Units (Text (From .. Text'Last), Columns);
                  --  A character wider than the panel is a row of its own.
                  Take : Natural :=
                    (if Fits'Length > 0 then Fits'Length
                     else Natural'Max (1, Guikit.Utf8.Prefix_By_Units (Text (From .. Text'Last), 2)'Length));
               begin
                  --  Short of the line's end, break after the row's last space.
                  if From + Take - 1 < Text'Last then
                     for Index in reverse From + 1 .. From + Take - 1 loop
                        if Text (Index) = ' ' then
                           Take := Index - From + 1;
                           exit;
                        end if;
                     end loop;
                  end if;
                  Rows.Append
                    (Quick_Look_Row'
                       (Text => To_Unbounded_String (Text (From .. From + Take - 1)), Line => Number, First => From));
                  From := From + Take;
               end;
            end loop;
         end;
      end loop;
      return Rows;
   end Quick_Look_Wrapped_Rows;

   function Quick_Look_Max_Scroll
     (Look        : Quick_Look_Snapshot;
      Panel       : Quick_Look_Layout;
      Line_Height : Positive)
      return Natural
   is
      Rows  : constant Natural := Quick_Look_Text_Rows (Panel, Line_Height);
      Total : constant Natural :=
        Natural (Quick_Look_Wrapped_Rows (Look, Panel, Line_Height).Length) + (if Look.Text_Truncated then 1 else 0);
   begin
      return (if Total > Rows then Total - Rows else 0);
   end Quick_Look_Max_Scroll;

end Files.Rendering.Layouts.Dialogs;
