with Ada.Numerics.Elementary_Functions;
with Files.Settings;
separate (Files.Rendering.Layouts)
   function Zoom_At_X
     (X           : Integer;
      Slider      : Zoom_Slider_Span;
      Line_Height : Positive)
      return Positive
   is
      --  The zoom's ratio of the most to the least, whose logarithm the track
      --  spans.
      Zoom_Span_Log : constant Float :=
        Ada.Numerics.Elementary_Functions.Log
          (Float (Files.Settings.Max_Icon_Zoom) / Float (Files.Settings.Min_Icon_Zoom));
      Track_X, Track_W : Natural;
   begin
      Zoom_Slider_Track (Slider, Line_Height, Track_X, Track_W);
      if Track_W = 0 then
         return Files.Settings.Default_Icon_Zoom;
      end if;
      declare
         Along : constant Float :=
           Float'Max (0.0, Float'Min (1.0, Float (X - Track_X) / Float (Track_W)));
         Zoom  : constant Float :=
           Float (Files.Settings.Min_Icon_Zoom) * Ada.Numerics.Elementary_Functions.Exp (Along * Zoom_Span_Log);
         Step  : constant Float := Float (Files.Settings.Icon_Zoom_Step);
      begin
         return Files.Settings.Clamp_Icon_Zoom (Integer (Float'Rounding (Zoom / Step) * Step));
      end;
   end Zoom_At_X;
