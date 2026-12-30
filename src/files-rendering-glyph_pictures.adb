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

   --  Each pixel is looked at in this many places across and down.
   Samples      : constant := 8;

   function Colour_Key (Color : Guikit.Draw.Icon_Rgb) return String is
     (Color.R'Image & Color.G'Image & Color.B'Image);

   --  Pixels, kept under Key.
   function Kept (Key : String; Pixels : Guikit.Shared_Bytes.Byte_Vectors.Vector) return Guikit.Shared_Bytes.Bytes is
   begin
      if Natural (Pictures.Length) >= Max_Pictures then
         Pictures.Clear;
      end if;
      return Result : constant Guikit.Shared_Bytes.Bytes := Guikit.Shared_Bytes.To_Shared (Pixels) do
         Pictures.Insert (Key, Result);
      end return;
   end Kept;

   function Picture
     (Name, Theme : String;
      Size        : Positive;
      Color       : Guikit.Draw.Icon_Rgb)
      return Guikit.Shared_Bytes.Bytes
   is

      Text     : constant String := Guikit.Draw.Icon_Asset_Text (Name, Theme);
      Asset    : constant Guikit.Draw.Icon_Asset := Guikit.Draw.Parse_Icon_Asset (Text);
      Key      : constant String :=
        Name & "|" & Theme & Size'Image & Colour_Key (Color)
        & Ada.Containers.Hash_Type'Image (Ada.Strings.Hash (Text));
      Position : constant Picture_Maps.Cursor := Pictures.Find (Key);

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
      return Kept (Key, Pixels);
   end Picture;

   function Mark_Picture
     (Symbol             : Mark_Symbol;
      Disc, Ring         : Positive;
      Color, Ink, Ground : Guikit.Draw.Icon_Rgb)
      return Guikit.Shared_Bytes.Bytes
   is
      Key      : constant String :=
        "mark|" & Symbol'Image & Disc'Image & Ring'Image & Colour_Key (Color) & Colour_Key (Ink) & Colour_Key (Ground);
      Position : constant Picture_Maps.Cursor := Pictures.Find (Key);
      Side     : constant Positive := Disc + 2 * Ring;
      Radius   : constant Float := Float (Disc) / 2.0;
      Outer    : constant Float := 1.0 + Float (Ring) / Radius;

      type Part is (Nothing, In_Ground, In_Color, In_Ink);

      --  How far from the mark's middle a sample is, in the disc's radii.
      function Offset (Pixel, Sample : Natural) return Float is
        ((Float (Pixel) + (Float (Sample) + 0.5) / Float (Samples) - Float (Side) / 2.0) / Radius);

      function Is_Plus (X, Y : Float) return Boolean is
        ((abs X <= 0.55 and then abs Y <= 0.13) or else (abs X <= 0.13 and then abs Y <= 0.55));

      --  A pencil's outline, its point at the lower left.
      function Is_Pencil (X, Y : Float) return Boolean is
         type Corner is record
            X, Y : Float;
         end record;
         Corners : constant array (1 .. 5) of Corner :=
           [(-0.55, 0.55), (-0.46, 0.18), (0.27, -0.55), (0.55, -0.27), (-0.18, 0.46)];

         function Inner_Side (From, To : Corner) return Boolean is
           ((To.X - From.X) * (Y - From.Y) - (To.Y - From.Y) * (X - From.X) >= 0.0);
      begin
         --  On the inner side of every edge, the corners going round clockwise.
         return
           (for all Index in Corners'Range =>
              Inner_Side (Corners (Index), Corners (Index mod Corners'Last + 1)));
      end Is_Pencil;

      function Is_Symbol (X, Y : Float) return Boolean is
        (case Symbol is
            when Plus | Outlined_Plus => Is_Plus (X, Y),
            when Minus                => abs X <= 0.55 and then abs Y <= 0.13,
            when Pencil               => Is_Pencil (X, Y),
            when Exclamation          => abs X <= 0.14 and then (Y in -0.62 .. 0.18 or else Y in 0.36 .. 0.62));

      function Part_At (X, Y : Float) return Part is
         Away : constant Float := X * X + Y * Y;
      begin
         if Away > Outer * Outer then
            return Nothing;
         elsif Away > 1.0 then
            return In_Ground;
         elsif Symbol = Outlined_Plus then
            return (if Away > 0.8 * 0.8 or else Is_Symbol (X, Y) then In_Color else In_Ground);
         else
            return (if Is_Symbol (X, Y) then In_Ink else In_Color);
         end if;
      end Part_At;

      Pixels : Guikit.Shared_Bytes.Byte_Vectors.Vector;
   begin
      if Picture_Maps.Has_Element (Position) then
         return Picture_Maps.Element (Position);
      end if;
      Pixels.Reserve_Capacity (Ada.Containers.Count_Type (Side * Side * 4));
      for Row in 0 .. Side - 1 loop
         for Column in 0 .. Side - 1 loop
            declare
               Count   : array (Part) of Natural := [others => 0];
               Covered : Natural;

               function Mixed (Of_Ground, Of_Color, Of_Ink : Interfaces.Unsigned_8) return Interfaces.Unsigned_8 is
                 (if Covered = 0 then 0
                  else Interfaces.Unsigned_8
                    ((Count (In_Ground) * Natural (Of_Ground) + Count (In_Color) * Natural (Of_Color)
                      + Count (In_Ink) * Natural (Of_Ink)) / Covered));
            begin
               for Down in 0 .. Samples - 1 loop
                  for Across in 0 .. Samples - 1 loop
                     declare
                        Found : constant Part := Part_At (Offset (Column, Across), Offset (Row, Down));
                     begin
                        Count (Found) := Count (Found) + 1;
                     end;
                  end loop;
               end loop;
               Covered := Samples * Samples - Count (Nothing);
               Pixels.Append (Mixed (Ground.R, Color.R, Ink.R));
               Pixels.Append (Mixed (Ground.G, Color.G, Ink.G));
               Pixels.Append (Mixed (Ground.B, Color.B, Ink.B));
               Pixels.Append (Interfaces.Unsigned_8 (Covered * 255 / (Samples * Samples)));
            end;
         end loop;
      end loop;
      return Kept (Key, Pixels);
   end Mark_Picture;

end Files.Rendering.Glyph_Pictures;
