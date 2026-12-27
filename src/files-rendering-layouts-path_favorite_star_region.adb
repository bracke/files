separate (Files.Rendering.Layouts)
   function Path_Favorite_Star_Region
     (Width       : Natural;
      Toolbar_Top : Natural;
      Line_Height : Positive)
      return Path_Favorite_Star_Bounds
   is
      Toolbar      : constant Guikit.Layout.Toolbar_Layout :=
        Guikit.Layout.Calculate_Toolbar_Layout (Width, Line_Height);
      Field_Margin : constant Natural := Toolbar_Field_Margin (Line_Height);
      Pad          : constant Natural := Field_Padding (Line_Height);
      --  Box for the drawn favourite star (a filled/outline vector shape); a
      --  near-line-height square so the star reads clearly at the input height.
      Star_W       : constant Positive := Line_Height;
   begin
      if Toolbar.Middle_Width
        <= Guikit.Layout.Saturating_Add
             (Guikit.Layout.Saturating_Multiply (Field_Margin, 2), Guikit.Layout.Saturating_Add (Star_W, Pad))
      then
         return (others => <>);
      end if;
      return
        --  Against the field's right end, its padding kept.
        (X       =>
           Guikit.Layout.Saturating_Add (Toolbar.Middle_X, Toolbar.Middle_Width - Field_Margin - Pad - Star_W),
         Y       => Toolbar_Box_Y (Toolbar_Top, Line_Height),
         Width   => Star_W,
         Height  => Guikit.Layout.Toolbar_Input_Height (Line_Height),
         Visible => True);
   end Path_Favorite_Star_Region;
