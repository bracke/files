separate (Files.Rendering.Layouts.Dialogs)
   function Calculate_Quick_Look_Layout
     (Layout      : Layout_Metrics;
      Line_Height : Positive;
      Whole       : Boolean;
      Sound       : Boolean;
      Switch      : Files.Sound_Types.Sound_Switch := Files.Sound_Types.No_Switch)
      return Quick_Look_Layout
   is
      Padding   : constant Natural := Titled_Panel_Padding (Line_Height);
      --  A preview's own window is all panel down to its bottom bar.
      --  Otherwise a large centered panel: roughly three quarters of the
      --  window, with a sensible floor so it stays usable in tiny windows.
      Panel_W   : constant Natural :=
        (if Whole then Layout.Width
         else Natural'Min (Layout.Width, Natural'Max (Guikit.Layout.Saturating_Multiply (Line_Height, 16),
                                                      Bounded_Product_Divide (Layout.Width, 3, 4))));
      Panel_H   : constant Natural :=
        (if Whole then Natural'Max (0, Layout.Height - Layout.Bottom_Bar_Height)
         else Natural'Min (Layout.Height, Natural'Max (Guikit.Layout.Saturating_Multiply (Line_Height, 12),
                                                       Bounded_Product_Divide (Layout.Height, 3, 4))));
      Panel_X   : constant Natural :=
        Centered (Layout.Width, Panel_W);
      Panel_Y   : constant Natural :=
        (if Whole then 0 else Centered (Layout.Height, Panel_H));
      --  The title's row, which the window of a preview's own has in its frame.
      Edge      : constant Natural := Guikit.Layout.Panel_Edge_Inset (Line_Height);
      Title_H   : constant Natural :=
        (if Whole then 0
         else Natural'Min
                (Guikit.Layout.Saturating_Add (Line_Height, Guikit.Layout.Saturating_Multiply (Edge, 2)), Panel_H));
      --  The toolbar under it; over the view, left out rather than leave no
      --  row for the content.
      Wanted_H  : constant Natural := Toolbar_Height (Line_Height);
      Toolbar_H : constant Natural :=
        (if Whole then Natural'Min (Layout.Toolbar_Height, Panel_H)
         elsif Panel_H - Title_H < Guikit.Layout.Saturating_Add (Wanted_H, Line_Height) then 0
         else Wanted_H);
      Head_H    : constant Natural := Title_H + Toolbar_H;
      Horizontal_Padding : constant Natural := Natural'Min (Padding, Panel_W / 2);
      Top_Padding : constant Natural := Natural'Min (Edge, Panel_H - Head_H);
      --  The sound bar at the bottom, as high as a toolbar, where that leaves
      --  the content a row.
      Sound_H   : constant Natural :=
        (if Sound
           and then Panel_H - Head_H - Top_Padding > Guikit.Layout.Saturating_Add (Wanted_H, Line_Height)
         then Wanted_H else 0);
      Remaining_H : constant Natural := Panel_H - Head_H - Top_Padding - Sound_H;
      Bottom_Padding : constant Natural := Natural'Min (Padding, Remaining_H);
      Content_X : constant Natural := Guikit.Layout.Saturating_Add (Panel_X, Horizontal_Padding);
      Body_Y    : constant Natural := Guikit.Layout.Saturating_Add (Panel_Y, Head_H);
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
         Content_Y      => Body_Y + Top_Padding,
         Content_Width  => Panel_W - Used_W,
         Content_Height => Remaining_H - Bottom_Padding,
         Toolbar_Y      => Panel_Y + Title_H,
         Toolbar_Height => Toolbar_H,
         Body_Y         => Body_Y,
         Sound_Bar      =>
           (if Sound_H = 0 then (others => <>)
            else Calculate_Sound_Bar
              (Panel_X, Guikit.Layout.Saturating_Add (Panel_Y, Panel_H - Sound_H), Panel_W, Sound_H, Line_Height,
               Switch)),
         others         => <>)
      do
         if not Whole then
            --  A window of its own titles and closes the preview itself.
            Titled_Panel_Title
              (Panel_X, Panel_Y, Panel_W, Line_Height, Result.Title_X, Result.Title_Y, Result.Title_W);
            Result.Close_Button := Panel_Close_Button (Panel_X, Panel_Y, Panel_W, Panel_H, Line_Height);
         end if;

         --  The buttons from the left, where and as large as the window
         --  toolbar's are.
         declare
            Button_W : constant Natural := Guikit.Layout.Calculate_Toolbar_Layout (Panel_W, Line_Height).Button_Width;
            Box_Y    : constant Natural := Guikit.Layout.Toolbar_Input_Y (Line_Height);
            Box_H    : constant Natural := Guikit.Layout.Toolbar_Input_Height (Line_Height);
            --  Up to the search field, in a window that has room for one.
            Search   : constant Field_Text_Region := Preview_Search_Region (Panel_W, Line_Height);
            Room     : constant Natural :=
              (if Whole and then Search.Field_Width > 0 then Search.Field_X else Panel_W);
            Label_W  : constant Natural := Match_Count_Width (Line_Height);
            Left     : Natural := 0;
         begin
            for Button in Preview_Button loop
               if Button = Next_Page_Button
                 and then Room - Left >= Guikit.Layout.Saturating_Add (Label_W, Button_W)
               then
                  Result.Page_Label := (Panel_X + Left, Result.Toolbar_Y + Box_Y, Label_W, Box_H);
                  Left := Left + Label_W;
               end if;
               exit when Toolbar_H < Box_Y + Box_H or else Room - Left < Button_W;
               Result.Buttons (Button) := (Panel_X + Left, Result.Toolbar_Y + Box_Y, Button_W, Box_H);
               Left := Left + Button_W;
            end loop;
         end;
      end return;
   end Calculate_Quick_Look_Layout;
