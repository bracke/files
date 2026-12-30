separate (Files.Rendering.Layouts)
   function Filter_Field_Text_Region
     (Toolbar     : Guikit.Layout.Toolbar_Layout;
      Line_Height : Positive)
      return Field_Text_Region
   is
      Padding : constant Natural := Field_Padding (Line_Height);
      Field_X : constant Natural := Guikit.Layout.Filter_Input_Field_X (Toolbar);
      Field_W : constant Natural := Search_Bar_Button_X (Toolbar) - Field_X;
   begin
      return
        (X           => Guikit.Layout.Saturating_Add (Field_X, Padding),
         Width       =>
           (if Field_W > Guikit.Layout.Saturating_Multiply (Padding, 2)
            then Field_W - Guikit.Layout.Saturating_Multiply (Padding, 2)
            else 0),
         Field_X     => Field_X,
         Field_Width => Field_W);
   end Filter_Field_Text_Region;
