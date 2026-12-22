separate (Files.Rendering.Build_Frame_Commands.Draw_Bottom_Bar)
   --  The icon zoom slider: a thin track, filled up to the zoom, and a knob
   --  where the view's zoom sits; a press or drag along it sets the zoom.
   procedure Draw_Zoom_Slider is
      Slider : constant Files.Rendering.Layouts.Zoom_Slider_Span := Files.Rendering.Layouts.Zoom_Slider_Of (Bottom);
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
            Mid     : constant Natural := Guikit.Layout.Saturating_Add (Info_Btn_Y, Info_Btn_H / 2);
            Track_H : constant Positive := Positive'Max (2, Guikit.Layout.Scaled (2, Line_Height));
            Knob_W  : constant Positive := Positive'Max (4, Guikit.Layout.Scaled (6, Line_Height));
            Knob_H  : constant Natural := Natural'Min (Info_Btn_H, (Line_Height * 2) / 3);
            Knob_X  : constant Natural :=
              Files.Rendering.Layouts.Zoom_Knob_X (Snapshot.Icon_Zoom, Slider, Line_Height);
            Track_Y : constant Natural := (if Mid > Track_H / 2 then Mid - Track_H / 2 else 0);
            Knob_Y  : constant Natural := (if Mid > Knob_H / 2 then Mid - Knob_H / 2 else 0);
            Knob_L  : constant Natural := (if Knob_X > Knob_W / 2 then Knob_X - Knob_W / 2 else 0);
         begin
            Add_Rect (Track_X, Track_Y, Track_W, Track_H, Border_Color);
            if Knob_X > Track_X then
               Add_Rect (Track_X, Track_Y, Knob_X - Track_X, Track_H, Selection_Color);
            end if;
            Add_Rect (Knob_L, Knob_Y, Knob_W, Knob_H, Selection_Color);
         end;
      end if;
      Add_Tooltip (Slider.X, Bottom_Content_Y, Slider.Width, Bottom_Content_H, "status.icon_zoom.tooltip");
      Add_Accessibility_Node
        (Role_Button,
         Slider.X,
         Bottom_Content_Y,
         Slider.Width,
         Bottom_Content_H,
         Localized ("status.icon_zoom.label") & To_Unbounded_String (Positive'Image (Snapshot.Icon_Zoom) & " %"),
         Localized ("status.icon_zoom.tooltip"),
         Enabled => True);
   end Draw_Zoom_Slider;
