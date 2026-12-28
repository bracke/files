separate (Files.Rendering.Layouts.Dialogs)
--  A titled panel: the file's name, the rows, the page count and the
--  buttons, a gap between each. A window too low for it loses the foot.
function Calculate_Print_Dialog_Layout (Layout : Layout_Metrics; Line_Height : Positive) return Print_Dialog_Layout is
   use type Files.Print_Types.Print_Row;

   Pad      : constant Natural := Dialog_Padding (Line_Height);
   Gap      : constant Natural := Pad / 2;
   Row_H    : constant Natural := Guikit.Layout.Button_Height (Line_Height);
   Width    : constant Natural := Dialog_Box_Width (Layout, Line_Height);
   X        : constant Natural := Centered (Layout.Width, Width);
   Side_Pad : constant Natural := Natural'Min (Titled_Panel_Padding (Line_Height), Width / 2);
   Inner_W  : constant Natural := Width - 2 * Side_Pad;
   Left     : constant Natural := X + Side_Pad;
   Title_H  : constant Natural := Line_Height + Pad;
   Height   : constant Natural :=
     Natural'Min
       (Layout.Height, Title_H + 2 * (Line_Height + Pad) + Files.Print_Types.Print_Row'Pos
          (Files.Print_Types.Print_Row'Last) * (Row_H + Gap) + 2 * (Row_H + Pad));
   Y        : constant Natural := Centered (Layout.Height, Height);
   Bottom   : constant Natural := Y + Height;

   function Cells (Key : String) return Natural is
     (Guikit.Layout.Label_Pixel_Width
        (Files.Localization.Text (Key), Guikit.Layout.Caret_Advance_Width (Line_Height)));
   Label_W  : constant Natural :=
     Natural'Min
       (Inner_W / 2,
        Natural'Max (Cells ("print.printer"), Natural'Max (Cells ("print.copies"), Cells ("print.sides"))));
   Button_W : constant Natural := Natural'Min (Row_H, (Inner_W - Label_W) / 4);
   Value_X  : constant Natural := Left + Label_W + Natural'Min (Pad, (Inner_W - Label_W) / 4);
   Up_X     : constant Natural := Left + Inner_W - Button_W;
   Down_X   : constant Natural := Up_X - Button_W;
   Next_Y   : Natural := Y + Title_H;

   --  What of Wanted fits above the panel's bottom.
   function Fitting (At_Y, Wanted : Natural) return Natural is (if At_Y + Wanted <= Bottom then Wanted else 0);

   Cancel_W : constant Natural := Natural'Min (Inner_W / 2, Text_Button_Width ("print.cancel", Line_Height));
   Print_W  : constant Natural := Natural'Min (Inner_W / 2, Text_Button_Width ("print.now", Line_Height));
begin
   return Result : Print_Dialog_Layout do
      Result.X := X;
      Result.Y := Y;
      Result.Width := Width;
      Result.Height := Height;
      Titled_Panel_Title (X, Y, Width, Line_Height, Result.Title_X, Result.Title_Y, Result.Title_W);
      Result.Close_Button := Panel_Close_Button (X, Y, Width, Height, Line_Height);
      Result.Name := (Left, Next_Y, Inner_W, Fitting (Next_Y, Line_Height));
      Next_Y := Next_Y + Line_Height + Pad;
      for Row in Files.Print_Types.Print_Row loop
         Result.Rows (Row) :=
           (Label   => (Left, Next_Y, Label_W, Fitting (Next_Y, Row_H)),
            Value   => (Value_X, Next_Y, (if Down_X > Value_X then Down_X - Value_X else 0), Fitting (Next_Y, Row_H)),
            Back    => (Down_X, Next_Y, Button_W, Fitting (Next_Y, Row_H)),
            Forward => (Up_X, Next_Y, Button_W, Fitting (Next_Y, Row_H)));
         Next_Y := Next_Y + Row_H + (if Row = Files.Print_Types.Print_Row'Last then Pad else Gap);
      end loop;
      Result.Pages := (Left, Next_Y, Inner_W, Fitting (Next_Y, Line_Height));
      Next_Y := Next_Y + Line_Height + Pad;
      Result.Cancel := (Left + Inner_W - Cancel_W, Next_Y, Cancel_W, Fitting (Next_Y, Row_H));
      Result.Print :=
        (Integer'Max (Left, Result.Cancel.X - Pad - Print_W), Next_Y,
         Natural'Min (Print_W, Result.Cancel.X - Left), Fitting (Next_Y, Row_H));
   end return;
end Calculate_Print_Dialog_Layout;
