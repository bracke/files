with Files.Localization;
separate (Files.Rendering.Layouts.Tree)
   function Tree_Pick_Buttons
     (Panel       : Tree_Panel_Layout;
      Line_Height : Positive)
      return Tree_Pick_Button_Layout
   is
      Row_H  : constant Natural := Panel.Row_Height;
      Height : constant Natural := Natural'Min (Row_H, Guikit.Layout.Button_Height (Line_Height));
      Gap    : constant Natural := Natural'Min (Field_Padding (Line_Height), Panel.Width / 6);
      --  The most each may take: half of what the three gaps leave.
      Half   : constant Natural := (Panel.Width - 3 * Gap) / 2;

      function Width_Of (Label_Key : String) return Natural is
        (Natural'Min (Half, Guikit.Layout.Button_Width (Files.Localization.Text (Label_Key), Line_Height)));

      Choose_W : constant Natural := Width_Of ("tree.pick.choose");
      Cancel_W : constant Natural := Width_Of ("tree.pick.cancel");
   begin
      --  Need room for the title band, at least one row, and the button bar.
      if Panel.Width = 0
        or else Row_H = 0
        or else Panel.Height <= Guikit.Layout.Saturating_Multiply (Row_H, 2)
      then
         return (others => <>);
      end if;

      return
        (Visible      => True,
         Choose_X     =>
           Guikit.Layout.Saturating_Add (Panel.X, Panel.Width - 2 * Gap - Cancel_W - Choose_W),
         Cancel_X     => Guikit.Layout.Saturating_Add (Panel.X, Panel.Width - Gap - Cancel_W),
         Y            =>
           Guikit.Layout.Saturating_Add (Panel.Y, Panel.Height - Row_H + (Row_H - Height) / 2),
         Choose_Width => Choose_W,
         Cancel_Width => Cancel_W,
         Height       => Height);
   end Tree_Pick_Buttons;
