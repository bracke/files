with Files.Rendering.Layouts.Menus;
separate (Files.Rendering.Build_Frame_Commands.Draw_Popups)
   --  Shown where the click hit-test finds its rows: a menu laid out with
   --  no width (no sort button) is neither drawn nor hit.
   procedure Draw_Sort_Menu is
      Menu      : constant Files.Rendering.Layouts.Menus.Sort_Menu_Layout :=
        Files.Rendering.Layouts.Menus.Calculate_Sort_Menu_Layout (Width, Height, Snapshot.Sort_Field, Line_Height);
   begin
      if Menu.Width > 0 then
         declare
            Row_H     : constant Natural := Menu.Row_Height;
            Rows_H    : constant Natural := Guikit.Layout.Saturating_Multiply (Row_H, Menu.Row_Count);
            Menu_H    : constant Natural := Menu.Height;
            Menu_X    : constant Natural := Menu.X;
            Menu_Y    : constant Natural := Menu.Y;
            Menu_W    : constant Natural := Menu.Width;
            Rows_Y    : constant Natural := Menu.Rows_Y;
            Row_X     : constant Natural := Guikit.Layout.Saturating_Add (Menu_X, 1);
            Row_W     : constant Natural := (if Menu_W > 2 then Menu_W - 2 else 0);
         begin
            --  Keyboard and pointer routing are confined to the open menu;
            --  publish the same scope to assistive technology.
            Draw_Modal_Chrome
              (Menu_X, Menu_Y, Menu_W, Menu_H, Overlay_Color, Role_List, Localized ("command.sort.menu"));

            declare
               Rows : Overlay_List_Row_Vectors.Vector;
            begin
               for Row in 1 .. Menu.Row_Count loop
                  declare
                     Field    : constant Files.Types.Sort_Field :=
                       Files.Rendering.Layouts.Menus.Sort_Menu_Row_Field (Row);
                     Selected : constant Boolean := Field = Snapshot.Sort_Field;
                     Label    : constant UString :=
                       To_Unbounded_String
                         (Sort_Field_Label (Field)
                          & (if Selected then " " & Direction_Text (Snapshot.Sort_Ascending) else ""));
                  begin
                     --  A row spans the whole menu for the pointer and
                     --  assistive technology.
                     Rows.Append
                       (Overlay_List_Row'(X           => Menu_X,
                         Y           => Files.Rendering.Layouts.Menus.Sort_Menu_Row_Top (Menu, Row),
                         Row_W       => Menu_W,
                         Row_H       => Row_H,
                         Label       => Label,
                         Description =>
                           Localized (Files.Commands.Description_Key (Files.Commands.Sort_Command (Field))),
                         Selected    => Selected,
                         Enabled     => Snapshot.Command_Enabled (Files.Commands.Sort_Command (Field)),
                         Highlighted => Row = Snapshot.Sort_Menu_Highlight,
                         Focused     => False));
                  end;
               end loop;

               --  The sort menu has no selected accent bar: the selection
               --  colour hides it against a selected row's background.
               Draw_Overlay_List
                 (Rows,
                  Region_X     => Row_X,
                  Region_Y     => Rows_Y,
                  Region_W     => Row_W,
                  Region_H     => Rows_H,
                  Row_Height   => Row_H,
                  Text_Padding => Files.Rendering.Layouts.Field_Padding (Line_Height),
                  Accent       => Selection_Color);
            end;
         end;
      end if;
   end Draw_Sort_Menu;
