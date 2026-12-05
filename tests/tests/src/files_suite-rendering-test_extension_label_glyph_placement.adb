with Files.Extension_Labels.Testing;

separate (Files_Suite.Rendering)
   procedure Test_Extension_Label_Glyph_Placement
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      use type Interfaces.Unsigned_8;
      Skip, First, Count : Natural;
   begin
      Files.Extension_Labels.Testing.Clip (3.0, 5, 20, Skip, First, Count);
      Files_Suite.Support.Assert_Equal (Skip, 0, "a glyph inside the label skips none of its pixels");
      Files_Suite.Support.Assert_Equal (First, 3, "a glyph inside the label lands where it says");
      Files_Suite.Support.Assert_Equal (Count, 5, "a glyph inside the label keeps all its pixels");

      Files.Extension_Labels.Testing.Clip (-1.0, 5, 20, Skip, First, Count);
      Files_Suite.Support.Assert_Equal (Skip, 1, "a negative bearing drops the glyph's pixel left of the label");
      Files_Suite.Support.Assert_Equal (First, 0, "a negative bearing's first kept pixel lands at the edge");
      Files_Suite.Support.Assert_Equal (Count, 4, "a negative bearing keeps the rest, its last pixel included");

      Files.Extension_Labels.Testing.Clip (17.0, 5, 20, Skip, First, Count);
      Files_Suite.Support.Assert_Equal (Count, 3, "a glyph past the far edge keeps what fits");

      Files.Extension_Labels.Testing.Clip (-6.0, 5, 20, Skip, First, Count);
      Files_Suite.Support.Assert_Equal (Count, 0, "a glyph wholly off the label keeps nothing");
      Files.Extension_Labels.Testing.Clip (25.0, 5, 20, Skip, First, Count);
      Files_Suite.Support.Assert_Equal (Count, 0, "a glyph past the label keeps nothing");

      Assert (Files.Extension_Labels.Testing.Combined_Coverage (255, 40) = 255,
              "a faint edge never lightens another glyph's solid ink");
      Assert (Files.Extension_Labels.Testing.Combined_Coverage (40, 200) = 200,
              "stronger coverage replaces fainter");
   end Test_Extension_Label_Glyph_Placement;
