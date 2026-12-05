with Interfaces;

--  What the suite reaches of Files.Extension_Labels that is not part of its interface.
package Files.Extension_Labels.Testing is

   --  One glyph's run of pixels along one axis clipped to the label
   --  (Files.Extension_Labels.Clipped_Span).
   --
   --  @param Offset Where the glyph's first pixel lies on the label.
   --  @param Extent How many pixels the glyph has along the axis.
   --  @param Room How many pixels the label has along the axis.
   --  @param Skip How many of the glyph's leading pixels fall off the label.
   --  @param First The label pixel its first kept one lands on.
   --  @param Count How many are kept.
   procedure Clip
     (Offset : Float;
      Extent : Natural;
      Room   : Natural;
      Skip   : out Natural;
      First  : out Natural;
      Count  : out Natural);

   --  The coverage a pixel two glyphs ink keeps.
   --
   --  @param Existing The coverage already on the label.
   --  @param Added The glyph's coverage at that pixel.
   --  @return The coverage the pixel keeps.
   function Combined_Coverage (Existing, Added : Interfaces.Unsigned_8) return Interfaces.Unsigned_8;

   --  The tallest label made (Files.Extension_Labels.Max_Label_Height).
   --
   --  @return The bound.
   function Max_Height return Natural;

   --  How many labels failed with an exception so far
   --  (Files.Extension_Labels.Failures).
   --
   --  @return The count.
   function Failures return Natural;

end Files.Extension_Labels.Testing;
