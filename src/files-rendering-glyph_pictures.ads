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

   --  What a round mark shows; Outlined_Plus has a plus in a ring, on the
   --  ground's colour.
   type Mark_Symbol is (Plus, Outlined_Plus, Minus, Pencil, Exclamation);

   --  A round mark as a picture, its edges smoothed: a disc with a symbol,
   --  and around it a ring in the ground's colour that sets it off from what
   --  it lies on.
   --
   --  @param Symbol What it shows.
   --  @param Disc The disc's width in pixels.
   --  @param Ring How wide the ring around it is.
   --  @param Color The disc's colour.
   --  @param Ink The symbol's.
   --  @param Ground The ring's.
   --  @return Its RGBA pixels, Disc and twice Ring wide and high.
   function Mark_Picture
     (Symbol             : Mark_Symbol;
      Disc, Ring         : Positive;
      Color, Ink, Ground : Guikit.Draw.Icon_Rgb)
      return Guikit.Shared_Bytes.Bytes;

end Files.Rendering.Glyph_Pictures;
