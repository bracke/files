with Files.Rendering.Layouts.Search_Bar;
separate (Files.Rendering.Build_Frame_Commands.Draw_Popups)
   --  Shown where the click hit-test finds its options.
   procedure Draw_Search_Menu is
      Menu   : constant Files.Rendering.Layouts.Search_Bar.Menu_Place :=
        Files.Rendering.Layouts.Search_Bar.Menu_Place_Of (Snapshot, Layout, Line_Height);
      Chosen : constant Positive := Files.Search_Bar.Chosen (Snapshot.Search_Choices, Snapshot.Search_Menu);
      Rows   : Overlay_List_Row_Vectors.Vector;
   begin
      if Menu.Width = 0 then
         return;
      end if;
      Draw_Modal_Chrome
        (Menu.X, Menu.Y, Menu.Width, Menu.Height, Role_List,
         Localized (Files.Search_Bar.Label_Key (Snapshot.Search_Menu)));
      for Option in 1 .. Menu.Row_Count loop
         Rows.Append
           (Overlay_List_Row'(X           => Menu.X,
             Y           =>
               Guikit.Layout.Saturating_Add
                 (Menu.Rows_Y, Guikit.Layout.Saturating_Multiply (Menu.Row_Height, Option - 1)),
             Row_W       => Menu.Width,
             Row_H       => Menu.Row_Height,
             Label       => Localized (Files.Search_Bar.Option_Key (Snapshot.Search_Menu, Option)),
             Description => Null_Unbounded_String,
             Selected    => Option = Chosen,
             Enabled     => True,
             Highlighted => Option = Snapshot.Search_Menu_Highlight,
             Focused     => False));
      end loop;
      --  No accent bar, as the sort menu has none.
      Draw_Overlay_List
        (Rows,
         Region_X   => Guikit.Layout.Saturating_Add (Menu.X, 1),
         Region_Y   => Menu.Rows_Y,
         Region_W   => (if Menu.Width > 2 then Menu.Width - 2 else 0),
         Region_H   => Guikit.Layout.Saturating_Multiply (Menu.Row_Height, Menu.Row_Count),
         Row_Height => Menu.Row_Height,
         Accent     => Selection_Color);
   end Draw_Search_Menu;
