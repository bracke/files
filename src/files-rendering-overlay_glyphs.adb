with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;

with Files.Rendering.Glyph_Pictures;

package body Files.Rendering.Overlay_Glyphs is

   function Overlay_Glyph
     (Name       : String;
      X, Y       : Natural;
      Size       : Positive;
      Enabled    : Boolean;
      Icon_Theme : Files.Icon_Themes.Icon_Theme;
      Theme      : Guikit.Draw.Theme_Kind)
      return Guikit.Draw.Icon_Command
   is
      Theme_Name : constant String := Files.Icon_Themes.Image (Icon_Theme);
   begin
      return
        (X                => X,
         Y                => Y,
         Size             => Size,
         Icon_Id          => To_Unbounded_String (Name),
         Theme_Name       => To_Unbounded_String (Theme_Name),
         Thumbnail_Width  => Size,
         Thumbnail_Height => Size,
         Thumbnail_Pixels =>
           Files.Rendering.Glyph_Pictures.Picture
             (Name, Theme_Name, Size,
              Guikit.Draw.Icon_Rgb_For
                ((if Enabled then Guikit.Draw.Text_Color else Guikit.Draw.Disabled_Text_Color), Theme)),
         Overlay          => True,
         Draw_Width       => Size,
         Draw_Height      => Size,
         others           => <>);
   end Overlay_Glyph;

end Files.Rendering.Overlay_Glyphs;
