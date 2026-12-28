with Ada.Numerics.Elementary_Functions;
separate (Files.Rendering.Layouts)
   function Zoom_At_X
     (X           : Integer;
      Slider      : Zoom_Slider_Span;
      Line_Height : Positive;
      Limits      : Zoom_Limits)
      return Positive
   is
      --  The zoom's ratio of the most to the least, whose logarithm the track
      --  spans.
      Zoom_Span_Log : constant Float :=
        Ada.Numerics.Elementary_Functions.Log (Float (Limits.Most) / Float (Limits.Least));
      Track_X, Track_W : Natural;
   begin
      Zoom_Slider_Track (Slider, Line_Height, Track_X, Track_W);
      if Track_W = 0 then
         return 100;
      end if;
      declare
         Along : constant Float :=
           Float'Max (0.0, Float'Min (1.0, Float (X - Track_X) / Float (Track_W)));
         Zoom  : constant Float :=
           Float (Limits.Least) * Ada.Numerics.Elementary_Functions.Exp (Along * Zoom_Span_Log);
         Step  : constant Float := Float (Limits.Step);
      begin
         return
           Positive'Max
             (Limits.Least, Positive'Min (Limits.Most, Natural (Float'Rounding (Zoom / Step) * Step)));
      end;
   end Zoom_At_X;
