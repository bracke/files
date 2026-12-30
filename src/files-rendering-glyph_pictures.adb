with Ada.Containers.Indefinite_Hashed_Maps;
with Ada.Strings.Hash;
with Interfaces;

package body Files.Rendering.Glyph_Pictures is

   --  The pictures made, by icon, theme, size, colour and definition: one
   --  made anew would have the icon atlas filled again each frame.
   package Picture_Maps is new Ada.Containers.Indefinite_Hashed_Maps
     (Key_Type        => String,
      Element_Type    => Guikit.Shared_Bytes.Bytes,
      Hash            => Ada.Strings.Hash,
      Equivalent_Keys => "=",
      "="             => Guikit.Shared_Bytes."=");

   Pictures     : Picture_Maps.Map;

   Max_Pictures : constant := 64;

   function Picture
     (Name, Theme : String;
      Size        : Positive;
      Color       : Guikit.Draw.Icon_Rgb)
      return Guikit.Shared_Bytes.Bytes
   is

      Text     : constant String := Guikit.Draw.Icon_Asset_Text (Name, Theme);
      Asset    : constant Guikit.Draw.Icon_Asset := Guikit.Draw.Parse_Icon_Asset (Text);
      Key      : constant String :=
        Name & "|" & Theme & Size'Image & Color.R'Image & Color.G'Image & Color.B'Image
        & Ada.Containers.Hash_Type'Image (Ada.Strings.Hash (Text));
      Position : constant Picture_Maps.Cursor := Pictures.Find (Key);

      --  Each pixel is looked at in this many places across and down.
      Samples  : constant := 8;

      function Grid (Pixel, Sample : Natural) return Float is
        ((Float (Pixel) + (Float (Sample) + 0.5) / Float (Samples)) * Float (Asset.Grid) / Float (Size));

      --  Whether (X, Y), on the grid, is in the icon.
      function Is_In (X, Y : Float) return Boolean is
         function Side (X1, Y1, X2, Y2 : Natural) return Float is
           ((X - Float (X1)) * (Float (Y2) - Float (Y1)) - (Y - Float (Y1)) * (Float (X2) - Float (X1)));

         function Within (Tri : Guikit.Draw.Icon_Asset_Tri) return Boolean is
            A : constant Float := Side (Tri.X1, Tri.Y1, Tri.X2, Tri.Y2);
            B : constant Float := Side (Tri.X2, Tri.Y2, Tri.X3, Tri.Y3);
            C : constant Float := Side (Tri.X3, Tri.Y3, Tri.X1, Tri.Y1);
         begin
            return
              (A >= 0.0 and then B >= 0.0 and then C >= 0.0)
              or else (A <= 0.0 and then B <= 0.0 and then C <= 0.0);
         end Within;
      begin
         return
           (for some Rect of Asset.Rectangles =>
              X >= Float (Rect.Grid_X) and then X < Float (Rect.Grid_X + Rect.Grid_W)
              and then Y >= Float (Rect.Grid_Y) and then Y < Float (Rect.Grid_Y + Rect.Grid_H))
           or else (for some Tri of Asset.Triangles => Within (Tri));
      end Is_In;

      Pixels  : Guikit.Shared_Bytes.Byte_Vectors.Vector;
      Covered : Natural;
   begin
      if Picture_Maps.Has_Element (Position) then
         return Picture_Maps.Element (Position);
      elsif not Asset.Valid then
         return Guikit.Shared_Bytes.Empty;
      end if;
      Pixels.Reserve_Capacity (Ada.Containers.Count_Type (Size * Size * 4));
      for Row in 0 .. Size - 1 loop
         for Column in 0 .. Size - 1 loop
            Covered := 0;
            for Down in 0 .. Samples - 1 loop
               for Across in 0 .. Samples - 1 loop
                  if Is_In (Grid (Column, Across), Grid (Row, Down)) then
                     Covered := Covered + 1;
                  end if;
               end loop;
            end loop;
            Pixels.Append (Color.R);
            Pixels.Append (Color.G);
            Pixels.Append (Color.B);
            Pixels.Append (Interfaces.Unsigned_8 (Covered * 255 / (Samples * Samples)));
         end loop;
      end loop;
      if Natural (Pictures.Length) >= Max_Pictures then
         Pictures.Clear;
      end if;
      return Result : constant Guikit.Shared_Bytes.Bytes := Guikit.Shared_Bytes.To_Shared (Pixels) do
         Pictures.Insert (Key, Result);
      end return;
   end Picture;

end Files.Rendering.Glyph_Pictures;
