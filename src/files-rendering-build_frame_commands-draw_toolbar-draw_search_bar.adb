with Files.Rendering.Layouts.Search_Bar;
with Guikit.Dropdown;
separate (Files.Rendering.Build_Frame_Commands.Draw_Toolbar)
   --  The search bar under the toolbar: a label and a box for each menu, the
   --  pattern switch and the button that takes everything back.
   procedure Draw_Search_Bar is
      use type Files.Search_Bar.Control;
      Top    : constant Natural := Files.Rendering.Layouts.Search_Bar.Top_Of (Snapshot, Line_Height);
      Bar_H  : constant Natural := Files.Rendering.Layouts.Search_Bar.Height_Of (Snapshot, Width, Line_Height);
      Places : constant Files.Rendering.Layouts.Search_Bar.Control_Places :=
        Files.Rendering.Layouts.Search_Bar.Shown_Places (Snapshot, Width, Line_Height);

      --  The box of a menu with its label before it.
      procedure Draw_Menu_Box (Which : Files.Search_Bar.Menu) is
         Item    : Files.Rendering.Layouts.Search_Bar.Control_Place renames Places (Which);
         Label   : constant UString := Localized (Files.Search_Bar.Label_Key (Which));
         Option  : constant UString :=
           Localized (Files.Search_Bar.Option_Key (Which, Files.Search_Bar.Chosen (Snapshot.Search_Choices, Which)));
      begin
         Add_Text
           (Item.Label_X,
            Guikit.Layout.Saturating_Add
              (Item.Y, (if Item.Height > Line_Height then (Item.Height - Line_Height) / 2 else 0)),
            Item.Label_Width, Line_Height, Label, Muted_Text_Color, Fit => True);
         Guikit.Dropdown.Draw_Box
           (Result.Rectangles, Result.Text, Layout.Width, Layout.Height, Item.X, Item.Y, Item.Width, Item.Height,
            Line_Height, Option,
            Open => Snapshot.Search_Menu_Open and then Snapshot.Search_Menu = Which);
         Add_Accessibility_Node
           (Role_Button, Item.X, Item.Y, Item.Width, Item.Height, Label, Option,
            Focused => Snapshot.Search_Has_Keyboard and then Snapshot.Search_Focused = Which);
      end Draw_Menu_Box;

      --  A button that runs a command, with a glyph as the toolbar's have.
      procedure Draw_Command_Button (Which : Files.Search_Bar.Control; Command : Files.Commands.Command_Id) is
         Item : Files.Rendering.Layouts.Search_Bar.Control_Place renames Places (Which);
      begin
         Draw_Toolbar_Button
           (Command, Item.X, Item.Y, Item.Width, Item.Height,
            Enabled  => Snapshot.Command_Enabled (Command),
            Name_Key => Files.Search_Bar.Label_Key (Which));
      end Draw_Command_Button;
   begin
      Add_Rect (0, Top, Width, Bar_H, Toolbar_Color);
      if Bar_H > 0 then
         Add_Rect (0, Top + Bar_H - 1, Width, 1, Border_Color);
      end if;
      for Which in Files.Search_Bar.Menu loop
         Draw_Menu_Box (Which);
      end loop;
      declare
         Switch : Files.Rendering.Layouts.Search_Bar.Control_Place renames Places (Files.Search_Bar.Pattern_Switch);
      begin
         Add_Text_Button
           (Switch.X, Switch.Y, Switch.Width, Switch.Height, "search.bar.pattern",
            On      => Snapshot.Search_Choices.Pattern,
            Overlay => False,
            Caption => Files.Search_Bar.Pattern_Label);
         Add_Tooltip (Switch.X, Switch.Y, Switch.Width, Switch.Height, "search.bar.pattern");
      end;
      declare
         Helper : Files.Rendering.Layouts.Search_Bar.Control_Place renames Places (Files.Search_Bar.Pattern_Helper);
      begin
         Add_Text_Button
           (Helper.X, Helper.Y, Helper.Width, Helper.Height, "regexp.open",
            Overlay => False,
            Caption => Files.Search_Bar.Helper_Label);
         Add_Tooltip (Helper.X, Helper.Y, Helper.Width, Helper.Height, "regexp.open");
      end;
      Draw_Command_Button (Files.Search_Bar.Save_Button, Files.Commands.Save_Search_Command);
      Draw_Command_Button (Files.Search_Bar.Reset_Button, Files.Commands.Clear_Filter_Command);
      if Snapshot.Search_Has_Keyboard then
         declare
            Item : Files.Rendering.Layouts.Search_Bar.Control_Place renames Places (Snapshot.Search_Focused);
         begin
            Guikit.Widgets.Draw_Focus_Ring
              (Result.Rectangles, Layout.Width, Layout.Height, Item.X, Item.Y, Item.Width, Item.Height);
         end;
      end if;
   end Draw_Search_Bar;
