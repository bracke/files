separate (Files.Rendering.Build_Frame_Commands)
   procedure Add_Caret
     (Region  : Files.Rendering.Layouts.Field_Text_Region;
      Y       : Natural;
      Field_H : Natural;
      Caret_X : Natural)
   is
   begin
      --  Caret_X pixels from the text's own origin: padding and any star
      --  reserve already taken, as the click-to-caret mapping reads them.
      Guikit.Widgets.Draw_Field_Caret
        (Result.Rectangles, Layout.Width, Layout.Height, Region.Field_X, Y, Region.Field_Width, Field_H,
         Caret_X     => Guikit.Layout.Saturating_Add (Region.X, Caret_X),
         Line_Height => Line_Height);
   end Add_Caret;
