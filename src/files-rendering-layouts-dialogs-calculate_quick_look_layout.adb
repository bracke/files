separate (Files.Rendering.Layouts.Dialogs)
   function Calculate_Quick_Look_Layout
     (Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Quick_Look_Layout
   is
      Padding   : constant Natural := Titled_Panel_Padding (Line_Height);
      --  A preview's own window, whose layout has no toolbar, is all panel.
      Whole     : constant Boolean := Layout.Toolbar_Height = 0;
      --  Otherwise a large centered panel: roughly three quarters of the
      --  window, with a sensible floor so it stays usable in tiny windows.
      Panel_W   : constant Natural :=
        (if Whole then Layout.Width
         else Natural'Min (Layout.Width, Natural'Max (Guikit.Layout.Saturating_Multiply (Line_Height, 16),
                                                      Bounded_Product_Divide (Layout.Width, 3, 4))));
      Panel_H   : constant Natural :=
        (if Whole then Layout.Height
         else Natural'Min (Layout.Height, Natural'Max (Guikit.Layout.Saturating_Multiply (Line_Height, 12),
                                                       Bounded_Product_Divide (Layout.Height, 3, 4))));
      Panel_X   : constant Natural :=
        Centered (Layout.Width, Panel_W);
      Panel_Y   : constant Natural :=
        Centered (Layout.Height, Panel_H);
      --  The title band reserves one line height plus padding at the top.
      Desired_Title_H : constant Natural := Guikit.Layout.Saturating_Add (Line_Height, Padding);
      Title_H   : constant Natural := Natural'Min (Desired_Title_H, Panel_H);
      Horizontal_Padding : constant Natural := Natural'Min (Padding, Panel_W / 2);
      Remaining_H : constant Natural := Panel_H - Title_H;
      Bottom_Padding : constant Natural := Natural'Min (Padding, Remaining_H);
      Content_X : constant Natural := Guikit.Layout.Saturating_Add (Panel_X, Horizontal_Padding);
      Content_Y : constant Natural := Guikit.Layout.Saturating_Add (Panel_Y, Title_H);
      Used_W    : constant Natural := Guikit.Layout.Saturating_Multiply (Horizontal_Padding, 2);
   begin
      return Result : Quick_Look_Layout :=
        (X              => Panel_X,
         Y              => Panel_Y,
         Width          => Panel_W,
         Height         => Panel_H,
         Content_X      => Content_X,
         Content_Y      => Content_Y,
         Content_Width  => Panel_W - Used_W,
         Content_Height => Remaining_H - Bottom_Padding,
         Close_Button   => Panel_Close_Button (Panel_X, Panel_Y, Panel_W, Panel_H, Line_Height),
         others         => 0)
      do
         Titled_Panel_Title (Panel_X, Panel_Y, Panel_W, Line_Height, Result.Title_X, Result.Title_Y, Result.Title_W);
         --  The Open button takes the right end of the title's width, and
         --  the title gives it up; a title too short for both keeps it all.
         declare
            Button_W : constant Natural := Guikit.Layout.Saturating_Multiply (Line_Height, 5);
            Taken    : constant Natural := Guikit.Layout.Saturating_Add (Button_W, Padding);
         begin
            if Whole then
               --  The window titles and closes the preview: the row holds
               --  the Open button alone, at its right end.
               Result.Close_Button := (others => <>);
               Result.Title_W := 0;
               if Panel_W > Guikit.Layout.Saturating_Add (Button_W, 2 * Horizontal_Padding) then
                  Result.Open_X      := Panel_X + Panel_W - Horizontal_Padding - Button_W;
                  Result.Open_Y      := Result.Title_Y;
                  Result.Open_Width  := Button_W;
                  Result.Open_Height := Line_Height;
                  if Result.Open_X > Guikit.Layout.Saturating_Add (Panel_X + Horizontal_Padding, Taken) then
                     Result.Full_X      := Result.Open_X - Taken;
                     Result.Full_Y      := Result.Title_Y;
                     Result.Full_Width  := Button_W;
                     Result.Full_Height := Line_Height;
                     if Result.Full_X > Guikit.Layout.Saturating_Add (Panel_X + Horizontal_Padding, Taken) then
                        Result.Screen_X      := Result.Full_X - Taken;
                        Result.Screen_Y      := Result.Title_Y;
                        Result.Screen_Width  := Button_W;
                        Result.Screen_Height := Line_Height;
                     end if;
                  end if;
               end if;
            elsif Result.Title_W > Guikit.Layout.Saturating_Add (Taken, Button_W) then
               Result.Title_W     := Result.Title_W - Taken;
               Result.Open_X      := Guikit.Layout.Saturating_Add (Result.Title_X, Result.Title_W) + Padding / 2;
               Result.Open_Y      := Result.Title_Y;
               Result.Open_Width  := Button_W;
               Result.Open_Height := Line_Height;
               --  Full size, left of it, if the title has room for both.
               if Result.Title_W > Guikit.Layout.Saturating_Add (Taken, Button_W) then
                  Result.Title_W     := Result.Title_W - Taken;
                  Result.Full_X      := Result.Open_X - Taken;
                  Result.Full_Y      := Result.Title_Y;
                  Result.Full_Width  := Button_W;
                  Result.Full_Height := Line_Height;
                  if Result.Title_W > Guikit.Layout.Saturating_Add (Taken, Button_W) then
                     Result.Title_W       := Result.Title_W - Taken;
                     Result.Screen_X      := Result.Full_X - Taken;
                     Result.Screen_Y      := Result.Title_Y;
                     Result.Screen_Width  := Button_W;
                     Result.Screen_Height := Line_Height;
                  end if;
               end if;
            end if;
         end;
      end return;
   end Calculate_Quick_Look_Layout;
