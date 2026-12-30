with Guikit.Draw;
with Guikit.Shared_Bytes;

--  A one-colour glyph as a picture for the overlay layer, which has no
--  triangles to draw it with.
private package Files.Rendering.Glyph_Pictures is

   --  An icon as a picture, all in one colour, its edges smoothed: how much
   --  of a pixel is in the icon is how opaque it is.
   --
   --  @param Name Icon id.
   --  @param Theme Icon theme name, "" for the default.
   --  @param Size Width and height in pixels.
   --  @param Color Its colour.
   --  @return Its RGBA pixels, empty for an icon that has no definition.
   function Picture
     (Name, Theme : String;
      Size        : Positive;
      Color       : Guikit.Draw.Icon_Rgb)
      return Guikit.Shared_Bytes.Bytes;

end Files.Rendering.Glyph_Pictures;
