with Guikit.Draw;

with Files.Icon_Themes;

--  A toolbar's glyph as a picture over an overlay, which has no vector layer
--  of its own.
package Files.Rendering.Overlay_Glyphs is

   --  A toolbar's glyph as a picture for the overlay layer, which has no
   --  triangles to draw it with; its edges are smooth.
   --
   --  @param Name The glyph's icon id ("toolbar-back").
   --  @param X Left edge.
   --  @param Y Top edge.
   --  @param Size Side of its square.
   --  @param Enabled Whether what it stands for can be used; muted if not.
   --  @param Icon_Theme The icon theme.
   --  @param Theme The colours in use.
   --  @return The icon command.
   function Overlay_Glyph
     (Name       : String;
      X, Y       : Natural;
      Size       : Positive;
      Enabled    : Boolean;
      Icon_Theme : Files.Icon_Themes.Icon_Theme;
      Theme      : Guikit.Draw.Theme_Kind)
      return Guikit.Draw.Icon_Command;

end Files.Rendering.Overlay_Glyphs;
