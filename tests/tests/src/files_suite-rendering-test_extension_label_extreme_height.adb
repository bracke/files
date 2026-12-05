with Files.Extension_Labels.Testing;
with Guikit.Shared_Bytes;
separate (Files_Suite.Rendering)
   procedure Test_Extension_Label_Extreme_Height
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      use type Interfaces.Unsigned_8;
      Failed_Before : constant Natural := Files.Extension_Labels.Testing.Failures;

      procedure Fails_Closed (Height : Natural; What : String) is
         Label : constant Files.Extension_Labels.Label :=
           Files.Extension_Labels.Label_For ("txt", Height, Theme_Dark);
      begin
         Files_Suite.Support.Assert_Equal (Label.Width, 0, What & " fails closed (width)");
         Files_Suite.Support.Assert_Equal (Label.Height, 0, What & " fails closed (height)");
         Assert (Label.Pixels.Is_Empty, What & " fails closed (pixels)");
      end Fails_Closed;

      function To_Byte (Channel : Float) return Interfaces.Unsigned_8 is
        (Interfaces.Unsigned_8 (Natural'Min (255, Natural (Float'Max (0.0, Channel) * 255.0))));
   begin
      --  A size past the bound is refused before any renderer is loaded for
      --  it: no exception is caught on the way, the largest height included.
      Fails_Closed (Files.Extension_Labels.Testing.Max_Height + 1, "a label taller than the bound");
      Fails_Closed (Natural'Last, "the largest height");
      Fails_Closed (0, "a zero height");
      Files_Suite.Support.Assert_Equal
        (Files.Extension_Labels.Testing.Failures, Failed_Before, "a refused size fails closed without an exception");

      --  A real label: cropped to its ink on every side and tinted the
      --  theme's canvas colour throughout.
      declare
         Label : constant Files.Extension_Labels.Label := Files.Extension_Labels.Label_For ("txt", 15, Theme_Dark);
         Color : constant Guikit.Draw.Palette_Color :=
           Guikit.Draw.Color_For (Guikit.Draw.Canvas_Color, Theme_Dark);
         W     : constant Natural := Label.Width;
         H     : constant Natural := Label.Height;

         function Alpha (Col, Row : Natural) return Interfaces.Unsigned_8 is
           (Guikit.Shared_Bytes.Element (Label.Pixels, (Row * W + Col) * 4 + 4));

         function Row_Inked (Row : Natural) return Boolean is
           (for some Col in 0 .. W - 1 => Alpha (Col, Row) > 0);

         function Column_Inked (Col : Natural) return Boolean is
           (for some Row in 0 .. H - 1 => Alpha (Col, Row) > 0);
      begin
         Assert (W > 0 and then H > 0, "a real extension makes a label");
         Files_Suite.Support.Assert_Equal
           (Guikit.Shared_Bytes.Length (Label.Pixels), W * H * 4, "the label holds four bytes per pixel");
         Assert (Row_Inked (0) and then Row_Inked (H - 1), "no transparent row is left above or below the ink");
         Assert (Column_Inked (0) and then Column_Inked (W - 1), "no transparent column is left beside the ink");
         for Index in 0 .. W * H - 1 loop
            if Guikit.Shared_Bytes.Element (Label.Pixels, Index * 4 + 4) > 0 then
               Assert (Guikit.Shared_Bytes.Element (Label.Pixels, Index * 4 + 1) = To_Byte (Color.R)
                       and then Guikit.Shared_Bytes.Element (Label.Pixels, Index * 4 + 2) = To_Byte (Color.G)
                       and then Guikit.Shared_Bytes.Element (Label.Pixels, Index * 4 + 3) = To_Byte (Color.B),
                       "every inked pixel is the canvas colour");
            end if;
         end loop;
         Files_Suite.Support.Assert_Equal
           (Files.Extension_Labels.Testing.Failures, Failed_Before, "a real label is made without an exception");
      end;
   end Test_Extension_Label_Extreme_Height;
