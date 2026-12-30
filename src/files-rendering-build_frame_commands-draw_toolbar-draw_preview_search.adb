with Files.Rendering.Layouts.Dialogs;
with Files.Search_Bar;
with Files.UI_Types;
with Guikit.Display_Text;
separate (Files.Rendering.Build_Frame_Commands.Draw_Toolbar)
   --  The field that searches a text preview, as the filter field looks, with
   --  the match shown and how many there are at its end, and beside it the
   --  search bar's two buttons for a regular expression.
   procedure Draw_Preview_Search is
      use type Files.Search_Bar.Control;
      Look   : Quick_Look_Snapshot renames Snapshot.Quick_Look;
      Region : constant Field_Text_Region :=
        Files.Rendering.Layouts.Dialogs.Preview_Search_Region (Layout.Width, Line_Height);
      Buttons : constant Files.Rendering.Layouts.Dialogs.Pattern_Button_Boxes :=
        Files.Rendering.Layouts.Dialogs.Preview_Pattern_Buttons (Layout.Width, Line_Height);
   begin
      if Region.Field_Width = 0 then
         return;
      end if;
      Guikit.Widgets.Draw_Search_Field
        (Result.Rectangles, Result.Text, Layout.Width, Layout.Height,
         Region.Field_X, Toolbar_Input_Y, Region.Field_Width, Toolbar_Input_H,
         Text_X      => Region.X,
         Text_Width  => Region.Width,
         Count_Width => Files.Rendering.Layouts.Dialogs.Match_Count_Width (Line_Height),
         Content     => To_String (Look.Search_Text),
         Cursor      => Snapshot.Text_Cursor_Position,
         Placeholder => To_String (Localized ("filter.placeholder")),
         Count       =>
           Guikit.Display_Text.Count_Text
             (Look.Current_Match, Natural (Look.Matches.Length), Goes_On => Look.Search_Goes_On),
         Line_Height => Line_Height,
         Focused     => Snapshot.Focus = Files.UI_Types.Focus_Preview_Search,
         Hovered     => Is_Hovered (Region.Field_X, Toolbar_Input_Y, Region.Field_Width, Toolbar_Input_H),
         Pressed     => Is_Pressed (Region.Field_X, Toolbar_Input_Y, Region.Field_Width, Toolbar_Input_H),
         Selected_From => Snapshot.Text_Selected_From,
         Selected_To   => Snapshot.Text_Selected_To,
         --  A text not searched to its end may still have some.
         Found         => Look.Search_Goes_On or else not Look.Matches.Is_Empty);
      for Which in Buttons'Range loop
         Draw_Pattern_Button
           (Which, Buttons (Which).X, Toolbar_Top + Buttons (Which).Y, Buttons (Which).Width, Buttons (Which).Height,
            On => Which = Files.Search_Bar.Pattern_Switch and then Look.Search_Pattern);
      end loop;
   end Draw_Preview_Search;
