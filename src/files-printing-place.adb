separate (Files.Printing)
procedure Place
  (Picture : Files.Images.Decoded_Image; Shape : Page_Shape; Margin : Natural; Page : in out Stream_Element_Array)
is
   Room_W : constant Positive := Positive'Max (1, Shape.Width - 2 * Natural'Min (Margin, Shape.Width / 3));
   Room_H : constant Positive := Positive'Max (1, Shape.Height - 2 * Natural'Min (Margin, Shape.Height / 3));

   --  Wide on a page that is tall, or the other way round.
   Turned : constant Boolean :=
     (Picture.Width > Picture.Height and then Room_W < Room_H)
     or else (Picture.Width < Picture.Height and then Room_W > Room_H);

   --  The picture's size as it lies on the page.
   From_W : constant Positive := (if Turned then Picture.Height else Picture.Width);
   From_H : constant Positive := (if Turned then Picture.Width else Picture.Height);
   Scale  : constant Float := Float'Min (Float (Room_W) / Float (From_W), Float (Room_H) / Float (From_H));
   To_W   : constant Positive := Integer'Min (Room_W, Integer'Max (1, Integer (Float (From_W) * Scale)));
   To_H   : constant Positive := Integer'Min (Room_H, Integer'Max (1, Integer (Float (From_H) * Scale)));
   Left   : constant Natural := (Shape.Width - To_W) / 2;
   Top    : constant Natural := (Shape.Height - To_H) / 2;

   subtype Channel is Natural range 0 .. 2;
   type Color is array (Channel) of Float;

   --  A pixel of the picture as it lies on the page, over white.
   function Pixel (X, Y : Natural) return Color is
      Column : constant Natural := (if Turned then Y else X);
      Row    : constant Natural := (if Turned then Picture.Height - 1 - X else Y);
      First  : constant Positive := Picture.Pixels.First_Index + (Row * Picture.Width + Column) * 4;
      Alpha  : constant Float := Float (Picture.Pixels.Element (First + 3)) / 255.0;
   begin
      return [for C in Channel => Float (Picture.Pixels.Element (First + C)) * Alpha + 255.0 * (1.0 - Alpha)];
   end Pixel;

   --  The mean of the pixels a dot of the page covers.
   function Mean (X0, X1, Y0, Y1 : Natural) return Color is
      Sum   : Color := [others => 0.0];
      Count : constant Float := Float ((X1 - X0 + 1) * (Y1 - Y0 + 1));
   begin
      for Y in Y0 .. Y1 loop
         for X in X0 .. X1 loop
            declare
               One : constant Color := Pixel (X, Y);
            begin
               Sum := [for C in Channel => Sum (C) + One (C)];
            end;
         end loop;
      end loop;
      return [for C in Channel => Sum (C) / Count];
   end Mean;

   --  Between the four pixels around a place, for a picture made larger.
   function Between (X, Y : Float) return Color is
      PX : constant Float := Float'Max (0.0, Float'Min (X, Float (From_W - 1)));
      PY : constant Float := Float'Max (0.0, Float'Min (Y, Float (From_H - 1)));
      X0 : constant Natural := Natural (Float'Floor (PX));
      Y0 : constant Natural := Natural (Float'Floor (PY));
      X1 : constant Natural := Natural'Min (X0 + 1, From_W - 1);
      Y1 : constant Natural := Natural'Min (Y0 + 1, From_H - 1);
      FX : constant Float := PX - Float (X0);
      FY : constant Float := PY - Float (Y0);
      A  : constant Color := Pixel (X0, Y0);
      B  : constant Color := Pixel (X1, Y0);
      C  : constant Color := Pixel (X0, Y1);
      D  : constant Color := Pixel (X1, Y1);
   begin
      return
        [for I in Channel =>
           (A (I) * (1.0 - FX) + B (I) * FX) * (1.0 - FY) + (C (I) * (1.0 - FX) + D (I) * FX) * FY];
   end Between;

   --  The first and last pixel under dot At_Dot, of From pixels on To dots.
   function First_Under (At_Dot, From, To : Natural) return Natural is
     (Natural (Long_Long_Integer (At_Dot) * Long_Long_Integer (From) / Long_Long_Integer (To)));
   function Last_Under (At_Dot, From, To : Natural) return Natural is
     (Natural'Max (First_Under (At_Dot, From, To), First_Under (At_Dot + 1, From, To) - 1));

   Dot : Color;
begin
   for Y in 0 .. To_H - 1 loop
      for X in 0 .. To_W - 1 loop
         Dot :=
           (if Scale > 1.0
            then Between ((Float (X) + 0.5) / Scale - 0.5, (Float (Y) + 0.5) / Scale - 0.5)
            else Mean (First_Under (X, From_W, To_W), Last_Under (X, From_W, To_W),
                       First_Under (Y, From_H, To_H), Last_Under (Y, From_H, To_H)));
         for C in Channel loop
            Page (Page'First + Stream_Element_Offset (((Top + Y) * Shape.Width + Left + X) * 3 + C)) :=
              Stream_Element (Integer'Max (0, Integer'Min (255, Integer (Dot (C)))));
         end loop;
      end loop;
   end loop;
end Place;
