separate (Files.Rendering.Layouts)
   function Filter_Scope_Chip_Width
     (Line_Height : Positive)
      return Natural
   is
      Cell_W : constant Natural := Guikit.Layout.Caret_Advance_Width (Line_Height);

      function Label_W (Key : String) return Natural is
      begin
         return Guikit.Layout.Label_Pixel_Width (Files.Localization.Text (Key), Cell_W);
      end Label_W;

      --  As wide as the widest scope's label, so the chip keeps its width
      --  whichever scope it shows.
      function Widest return Natural is
         Result : Natural := 0;
      begin
         for Scope in Files.UI_Types.Search_Scope loop
            Result := Natural'Max (Result, Label_W (Files.Rendering.Labels.Scope_Label_Key (Scope)));
         end loop;
         return Result;
      end Widest;
   begin
      return Guikit.Layout.Saturating_Add (Widest, Guikit.Layout.Saturating_Multiply (Field_Padding (Line_Height), 2));
   end Filter_Scope_Chip_Width;
