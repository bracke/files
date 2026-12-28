with Ada.Numerics.Elementary_Functions;
separate (Files.Rendering.Layouts)
   function Zoom_Knob_X
     (Zoom        : Positive;
      Slider      : Zoom_Slider_Span;
      Line_Height : Positive;
      Limits      : Zoom_Limits)
      return Natural
   is
      --  The zoom's ratio of the most to the least, whose logarithm the track
      --  spans.
      Zoom_Span_Log : constant Float :=
        Ada.Numerics.Elementary_Functions.Log (Float (Limits.Most) / Float (Limits.Least));
      Track_X, Track_W : Natural;
      Held : constant Positive := Positive'Max (Limits.Least, Positive'Min (Limits.Most, Zoom));
   begin
      Zoom_Slider_Track (Slider, Line_Height, Track_X, Track_W);
      return
        Track_X
        + Natural
            (Float'Rounding
               (Float (Track_W)
                * Ada.Numerics.Elementary_Functions.Log (Float (Held) / Float (Limits.Least))
                / Zoom_Span_Log));
   end Zoom_Knob_X;
