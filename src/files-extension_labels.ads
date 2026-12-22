with Guikit.Shared_Bytes;
with Interfaces;
with Guikit.Draw;

--  Prerendered file-extension labels for the large-icon extension tab.
--
--  The text renderer rasterizes glyphs at a single pixel size, so drawing the
--  extension small means downscaling those bitmaps -- which looks blurry. Here
--  each extension is rasterized once, at the small target height, into its own
--  RGBA bitmap and cached; the tab then draws that bitmap 1:1 so the small text
--  stays crisp.
package Files.Extension_Labels is

   type Label is record
      Width  : Natural := 0;
      Height : Natural := 0;
      Pixels : Guikit.Shared_Bytes.Bytes;   --  RGBA, row-major, top-left; shared, not copied per frame
   end record;

   --  Return a cached label for Ext rendered about Height pixels tall in Theme's
   --  Canvas_Color. Width = 0 when no glyphs could be produced (no font, empty
   --  extension, an unloadable renderer, or a Height above Max_Label_Height,
   --  refused before any renderer is loaded).
   --  @param Ext    the file extension to render (without a leading dot)
   --  @param Height the target glyph height in pixels
   --  @param Theme  the theme whose Canvas_Color tints the glyphs
   --  @param Ink    the theme colour the glyphs are drawn in: the text colour
   --    for a tab in the window's ground colour, the ground colour for a
   --    tab in a bright colour (a git mark)
   --  @return the cached label, with Width = 0 when nothing could be rendered
   function Label_For
     (Ext    : String;
      Height : Natural;
      Theme  : Guikit.Draw.Theme_Kind;
      Ink    : Guikit.Draw.Render_Color := Guikit.Draw.Text_Color)
      return Label;

private

   --  The tallest label made: a badge is a few dozen pixels tall at any
   --  zoom, and one far taller could not fit the renderer's atlas anyway,
   --  so a height past this is refused before a renderer is loaded for it
   --  (and before any arithmetic on it could overflow).
   Max_Label_Height : constant := 1_024;

   --  How many labels failed with an exception, in Rasterize or in
   --  Label_For, since the process started: a refused size fails closed
   --  without one.
   --
   --  @return The count.
   function Failures return Natural;

   --  Where one glyph's run of pixels along one axis lands on the label:
   --  how many of its leading pixels fall off the label's near edge
   --  (Source_Skip), the label pixel its first kept one lands on
   --  (Dest_First), and how many are kept (Count, 0 when none is).
   type Glyph_Span is record
      Source_Skip : Natural := 0;
      Dest_First  : Natural := 0;
      Count       : Natural := 0;
   end record;

   --  A glyph's run clipped to the label: one with a negative bearing
   --  (Offset < 0) keeps its pixels where they belong, dropping only those
   --  left of (or above) the label, and one reaching past Room keeps only
   --  what fits.
   --
   --  @param Offset Where the glyph's first pixel lies on the label.
   --  @param Extent How many pixels the glyph has along the axis.
   --  @param Room How many pixels the label has along the axis.
   --  @return The kept run.
   function Clipped_Span (Offset : Float; Extent, Room : Natural) return Glyph_Span;

   --  A pixel two glyphs both ink keeps the stronger coverage, so one
   --  glyph's faint edge never lightens another's solid ink.
   --
   --  @param Existing The coverage already on the label.
   --  @param Added The glyph's coverage at that pixel.
   --  @return The coverage the pixel keeps.
   function Combined_Coverage (Existing, Added : Interfaces.Unsigned_8) return Interfaces.Unsigned_8 is
     (if Interfaces."<" (Existing, Added) then Added else Existing);

end Files.Extension_Labels;
