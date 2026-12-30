separate (Files.Rendering.Build_Frame_Commands)
   procedure Draw_Zoom_Slider
     (Slider      : Zoom_Slider_Span;
      Zoom        : Positive;
      Limits      : Zoom_Limits;
      Name_Key    : String;
      Tooltip_Key : String)
   is
      --  The bar's height under its top line.
      Box_Y : constant Natural := Guikit.Layout.Saturating_Add (Bottom_Y, 1);
      Box_H : constant Natural := Natural'Max (0, Layout.Bottom_Bar_Height - 1);
      Track_X, Track_W : Natural;
   begin
      if Slider.Width = 0 or else Layout.Bottom_Bar_Height = 0 then
         return;
      end if;
      Files.Rendering.Layouts.Zoom_Slider_Track (Slider, Line_Height, Track_X, Track_W);
      Add_Button
        (Slider.X, Slider.Width,
         Selected => False,
         Hovered  => Is_Hovered (Slider.X, Bottom_Y, Slider.Width, Layout.Bottom_Bar_Height),
         Pressed  => Is_Pressed (Slider.X, Bottom_Y, Slider.Width, Layout.Bottom_Bar_Height),
         Enabled  => True);
      Add_Rect (Slider.X, Bottom_Y, 1, Layout.Bottom_Bar_Height, Border_Color);
      if Track_W > 0 then
         declare
            Mid     : constant Natural := Guikit.Layout.Saturating_Add (Box_Y, Box_H / 2);
            Track_H : constant Positive := Positive'Max (2, Guikit.Layout.Scaled (2, Line_Height));
            Knob_W  : constant Positive := Positive'Max (4, Guikit.Layout.Scaled (6, Line_Height));
            Knob_H  : constant Natural := Natural'Min (Box_H, (Line_Height * 2) / 3);
            Knob_X  : constant Natural :=
              Files.Rendering.Layouts.Zoom_Knob_X (Zoom, Slider, Line_Height, Limits);
            Track_Y : constant Natural := (if Mid > Track_H / 2 then Mid - Track_H / 2 else 0);
            Knob_Y  : constant Natural := (if Mid > Knob_H / 2 then Mid - Knob_H / 2 else 0);
            --  The dividers: the track's ends and what parts it in equal
            --  steps, over the preview's limits its doublings (50, 100, 200
            --  and 400 %).
            Parts   : constant := 5;
            Mark_H  : constant Natural := Natural'Min (Box_H, Positive'Max (4, Guikit.Layout.Scaled (8, Line_Height)));
            Mark_Y  : constant Natural := (if Mid > Mark_H / 2 then Mid - Mark_H / 2 else 0);
            Knob_L  : constant Natural := (if Knob_X > Knob_W / 2 then Knob_X - Knob_W / 2 else 0);
         begin
            for Part in 0 .. Parts loop
               Add_Rect (Track_X + Track_W * Part / Parts, Mark_Y, 1, Mark_H, Muted_Text_Color);
            end loop;
            Add_Rect (Track_X, Track_Y, Track_W, Track_H, Border_Color);
            if Knob_X > Track_X then
               Add_Rect (Track_X, Track_Y, Knob_X - Track_X, Track_H, Selection_Color);
            end if;
            Add_Rect (Knob_L, Knob_Y, Knob_W, Knob_H, Selection_Color);
         end;
      end if;
      Add_Tooltip (Slider.X, Bottom_Content_Y, Slider.Width, Bottom_Content_H, Tooltip_Key);
      Add_Accessibility_Node
        (Role_Slider,
         Slider.X,
         Bottom_Content_Y,
         Slider.Width,
         Bottom_Content_H,
         Localized (Name_Key),
         Localized (Tooltip_Key),
         Enabled => True);
      --  Its value is told beside the node (Files.Application.Zoom_Ranges).
      Result.Slider := (Zoom => Zoom, Limits => Limits);
   end Draw_Zoom_Slider;
