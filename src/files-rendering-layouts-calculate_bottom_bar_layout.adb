separate (Files.Rendering.Layouts)
   function Calculate_Bottom_Bar_Layout
     (Width       : Natural;
      Sort_Field  : Files.Types.Sort_Field;
      Line_Height : Positive)
      return Guikit.Layout.Bottom_Bar_Layout
   is
      Cell_W : constant Natural := Guikit.Layout.Caret_Advance_Width (Line_Height);

      --  Size the sort button to the active field's label only (plus the
      --  direction indicator), not the widest field, so it is never wider than
      --  the text it shows.
      Sort_Label_W : constant Natural :=
        Guikit.Layout.Label_Pixel_Width
          (Files.Localization.Text (Files.Commands.Sort_Label_Key (Sort_Field))
           & " "
           & Files.Localization.Text ("sort.direction.ascending"),
           Cell_W);
      Bottom : Guikit.Layout.Bottom_Bar_Layout :=
        Guikit.Layout.Calculate_Bottom_Bar_Layout
          (Width               => Width,
           Small_Label_Width   =>
             Guikit.Layout.Label_Pixel_Width (Files.Localization.Text
               (Files.Commands.View_Short_Label_Key (Files.Preference_Types.Small_Icons)), Cell_W),
           Large_Label_Width   =>
             Guikit.Layout.Label_Pixel_Width (Files.Localization.Text
               (Files.Commands.View_Short_Label_Key (Files.Preference_Types.Large_Icons)), Cell_W),
           Details_Label_Width =>
             Guikit.Layout.Label_Pixel_Width (Files.Localization.Text
               (Files.Commands.View_Short_Label_Key (Files.Preference_Types.Details)), Cell_W),
           Sort_Label_Width    => Sort_Label_W,
           Info_Label_Width    =>
             Guikit.Layout.Label_Pixel_Width (Files.Localization.Text ("command.info.toggle.short"), Cell_W),
           Line_Height         => Line_Height,
           --  The view buttons show pictures (View_Mode_Segments).
           Pictured_Views      => True);
      --  The icon zoom slider's room, taken from the status region's right
      --  end while that leaves the counts and the free space legible.
      Slider_W : constant Natural := Guikit.Layout.Scaled (120, Line_Height);
      Keep_W   : constant Natural := Guikit.Layout.Saturating_Multiply (Cell_W, 36);
   begin
      if Bottom.Info_Width >= Guikit.Layout.Saturating_Add (Slider_W, Keep_W) then
         Bottom.Info_Width := Bottom.Info_Width - Slider_W;
      end if;
      return Bottom;
   end Calculate_Bottom_Bar_Layout;
