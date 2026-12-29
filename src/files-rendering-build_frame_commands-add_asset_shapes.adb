separate (Files.Rendering.Build_Frame_Commands)
   procedure Add_Asset_Shapes
     (Asset    : Icon_Asset;
      X        : Natural;
      Y        : Natural;
      Size     : Natural;
      Precise  : Boolean;
      Color_Of : not null access function (Role : Icon_Asset_Color_Role) return Render_Color)
   is
      --  A distance on the grid in whole pixels, the nearest number.
      function Snapped (G : Natural) return Natural is
        (Guikit.Layout.Saturating_Add
           (Bounded_Product_Divide
              (Value       => Guikit.Layout.Saturating_Multiply (G, 2),
               Factor      => Size,
               Denominator => Asset.Grid), 1) / 2);

      --  A grid coordinate on the frame, on the nearest whole pixel: rounded
      --  down, a frame's right and bottom sides came out thicker than its
      --  left and top ones.
      function Snapped_X (G : Natural) return Natural is
        (Guikit.Layout.Saturating_Add
           (X, Snapped (G)));

      function Snapped_Y (G : Natural) return Natural is
        (Guikit.Layout.Saturating_Add
           (Y, Snapped (G)));

      --  A grid coordinate on the frame, at sub-pixel precision.
      function Exact_X (G : Natural) return Float is
        (Float (X) + Float (Size) * Float (G) / Float (Asset.Grid));

      function Exact_Y (G : Natural) return Float is
        (Float (Y) + Float (Size) * Float (G) / Float (Asset.Grid));

      function PX (G : Natural) return Float is
        (if Precise then Exact_X (G) else Float (Snapped_X (G)));

      function PY (G : Natural) return Float is
        (if Precise then Exact_Y (G) else Float (Snapped_Y (G)));
   begin
      for Rect of Asset.Rectangles loop
         declare
            Color : constant Render_Color := Color_Of (Rect.Role);
         begin
            if Precise then
               --  Two triangles, so the rectangle's edges land as precisely
               --  as a triangle's instead of snapping to whole pixels.
               declare
                  X1 : constant Float := Exact_X (Rect.Grid_X);
                  Y1 : constant Float := Exact_Y (Rect.Grid_Y);
                  X2 : constant Float := Exact_X (Rect.Grid_X + Rect.Grid_W);
                  Y2 : constant Float := Exact_Y (Rect.Grid_Y + Rect.Grid_H);
               begin
                  Add_Triangle (X1, Y1, X2, Y1, X2, Y2, Color);
                  Add_Triangle (X1, Y1, X2, Y2, X1, Y2, Color);
               end;
            else
               --  Both edges are snapped and the size is the distance
               --  between them, so rectangles that meet on the grid meet on
               --  the frame: a size rounded on its own could fall a pixel
               --  short and leave a gap between two halves of one shape.
               declare
                  Left   : constant Natural := Snapped_X (Rect.Grid_X);
                  Top    : constant Natural := Snapped_Y (Rect.Grid_Y);
                  Right  : constant Natural := Snapped_X (Rect.Grid_X + Rect.Grid_W);
                  Bottom : constant Natural := Snapped_Y (Rect.Grid_Y + Rect.Grid_H);
               begin
                  Add_Rect
                    (Left,
                     Top,
                     (if Right > Left then Right - Left else 1),
                     (if Bottom > Top then Bottom - Top else 1),
                     Color);
               end;
            end if;
         end;
      end loop;

      for Tri of Asset.Triangles loop
         Add_Triangle
           (PX (Tri.X1), PY (Tri.Y1), PX (Tri.X2), PY (Tri.Y2), PX (Tri.X3), PY (Tri.Y3), Color_Of (Tri.Role));
      end loop;
   end Add_Asset_Shapes;
