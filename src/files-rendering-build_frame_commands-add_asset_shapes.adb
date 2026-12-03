separate (Files.Rendering.Build_Frame_Commands)
   procedure Add_Asset_Shapes
     (Asset    : Icon_Asset;
      X        : Natural;
      Y        : Natural;
      Size     : Natural;
      Precise  : Boolean;
      Color_Of : not null access function (Role : Icon_Asset_Color_Role) return Render_Color)
   is
      --  A grid coordinate on the frame, snapped to a whole pixel.
      function Snapped_X (G : Natural) return Natural is
        (Guikit.Layout.Saturating_Add
           (X, Bounded_Product_Divide (Value => G, Factor => Size, Denominator => Asset.Grid)));

      function Snapped_Y (G : Natural) return Natural is
        (Guikit.Layout.Saturating_Add
           (Y, Bounded_Product_Divide (Value => G, Factor => Size, Denominator => Asset.Grid)));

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
               Add_Rect
                 (Snapped_X (Rect.Grid_X),
                  Snapped_Y (Rect.Grid_Y),
                  Natural'Max
                    (1, Bounded_Product_Divide (Value => Rect.Grid_W, Factor => Size, Denominator => Asset.Grid)),
                  Natural'Max
                    (1, Bounded_Product_Divide (Value => Rect.Grid_H, Factor => Size, Denominator => Asset.Grid)),
                  Color);
            end if;
         end;
      end loop;

      for Tri of Asset.Triangles loop
         Add_Triangle
           (PX (Tri.X1), PY (Tri.Y1), PX (Tri.X2), PY (Tri.Y2), PX (Tri.X3), PY (Tri.Y3), Color_Of (Tri.Role));
      end loop;
   end Add_Asset_Shapes;
