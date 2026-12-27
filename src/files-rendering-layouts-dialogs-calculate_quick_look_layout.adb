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
      --  The title band holds a row of buttons, with the same room below it
      --  as above, under the line that runs along the panel's top.
      Top_Line  : constant Natural := Guikit.Layout.Scaled (3, Line_Height);
      Edge      : constant Natural := Guikit.Layout.Panel_Edge_Inset (Line_Height);
      Button_H  : constant Natural := Guikit.Layout.Button_Height (Line_Height);
      Desired_Title_H : constant Natural :=
        Guikit.Layout.Saturating_Add
          (Guikit.Layout.Saturating_Add (Button_H, Top_Line),
           Guikit.Layout.Saturating_Multiply (Edge, 2));
      Title_H   : constant Natural := Natural'Min (Desired_Title_H, Panel_H);
      Horizontal_Padding : constant Natural := Natural'Min (Padding, Panel_W / 2);
      Remaining_H : constant Natural := Panel_H - Title_H;
      Bottom_Padding : constant Natural := Natural'Min (Padding, Remaining_H);
      Content_X : constant Natural := Guikit.Layout.Saturating_Add (Panel_X, Horizontal_Padding);
      Content_Y : constant Natural := Guikit.Layout.Saturating_Add (Panel_Y, Title_H);
      --  The scrollbar stands at the panel's right edge, in padding as wide as
      --  the bar at least.
      Right_Padding : constant Natural :=
        Natural'Min (Natural'Max (Padding, Scrollbar_Width (Layout)), Panel_W - Horizontal_Padding);
      Used_W    : constant Natural := Horizontal_Padding + Right_Padding;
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
         if Panel_H < Desired_Title_H then
            return;
         end if;

         --  The title and the close button stand in the middle of the row the
         --  buttons make. The buttons take its right end from the title, Open
         --  outermost, each as wide as its label; one the row has no room for
         --  is left out, and a title keeps a few letters.
         declare
            Button_Y : constant Natural := Panel_Y + Top_Line + Edge;
            Middle_Y : constant Natural := Button_Y + (Button_H - Line_Height) / 2;
            Gap      : constant Natural := Guikit.Layout.Scaled (4, Line_Height);
            --  What the buttons may not pass on the left, and where the next
            --  one ends.
            Left     : constant Natural :=
              (if Whole then Content_X
               else Guikit.Layout.Saturating_Add
                      (Result.Title_X, Guikit.Layout.Saturating_Multiply (Line_Height, 5)));
            Right    : Natural :=
              (if Whole then Panel_X + Panel_W - Horizontal_Padding
               else Guikit.Layout.Saturating_Add (Result.Title_X, Result.Title_W));
            Room     : Boolean := True;

            procedure Place (Label_Key : String; X, Y, Width, Height : out Natural) is
               Wanted : constant Natural := Text_Button_Width (Label_Key, Line_Height);
            begin
               Room := Room and then Right > Left and then Right - Left >= Wanted;
               X      := (if Room then Right - Wanted else 0);
               Y      := (if Room then Button_Y else 0);
               Width  := (if Room then Wanted else 0);
               Height := (if Room then Button_H else 0);
               if Room then
                  Right := (if X > Gap then X - Gap else 0);
               end if;
            end Place;
         begin
            Result.Title_Y := Middle_Y;
            Result.Close_Button.Y := Middle_Y;
            Place ("command.file.open", Result.Open_X, Result.Open_Y, Result.Open_Width, Result.Open_Height);
            Place
              ("command.view.full_screen",
               Result.Screen_X, Result.Screen_Y, Result.Screen_Width, Result.Screen_Height);
            Place
              ("command.view.preview_full_size",
               Result.Full_X, Result.Full_Y, Result.Full_Width, Result.Full_Height);
            if Whole then
               --  The window titles and closes the preview.
               Result.Close_Button := (others => <>);
               Result.Title_W := 0;
            elsif Right > Result.Title_X then
               Result.Title_W := Right - Result.Title_X;
            end if;
         end;
      end return;
   end Calculate_Quick_Look_Layout;
