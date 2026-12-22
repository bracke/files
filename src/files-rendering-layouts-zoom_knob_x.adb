with Ada.Numerics.Elementary_Functions;
with Files.Settings;
separate (Files.Rendering.Layouts)
   function Zoom_Knob_X
     (Zoom        : Positive;
      Slider      : Zoom_Slider_Span;
      Line_Height : Positive)
      return Natural
   is
      --  The zoom's ratio of the most to the least, whose logarithm the track
      --  spans.
      Zoom_Span_Log : constant Float :=
        Ada.Numerics.Elementary_Functions.Log
          (Float (Files.Settings.Max_Icon_Zoom) / Float (Files.Settings.Min_Icon_Zoom));
      Track_X, Track_W : Natural;
      Held : constant Positive := Files.Settings.Clamp_Icon_Zoom (Zoom);
   begin
      Zoom_Slider_Track (Slider, Line_Height, Track_X, Track_W);
      return
        Track_X
        + Natural
            (Float'Rounding
               (Float (Track_W)
                * Ada.Numerics.Elementary_Functions.Log (Float (Held) / Float (Files.Settings.Min_Icon_Zoom))
                / Zoom_Span_Log));
   end Zoom_Knob_X;
