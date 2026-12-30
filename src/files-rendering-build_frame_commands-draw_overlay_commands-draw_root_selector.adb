separate (Files.Rendering.Build_Frame_Commands.Draw_Overlay_Commands)
   --  The drive and place selector.
   procedure Draw_Root_Selector is
   begin
      --  The selector owns pointer and keyboard input while open.  Keep the
      --  inactive file view out of the accessibility frame.
      Draw_Modal_Chrome
        (Root_Selector.X, Root_Selector.Y, Root_Selector.Width, Root_Selector.Height,
         Role_List, Localized ("accessibility.root_selector"));

      if Natural (Root_Rows.Length) > 0 then
         declare
            First_Row  : constant Root_Path_Layout := Root_Rows.First_Element;
            Row_H      : constant Natural := Root_Selector.Row_Height;
            Inner_H    : constant Natural :=
              (if Row_H > Guikit.Layout.Saturating_Multiply (Root_Selector_Padding (Line_Height), 2)
               then Row_H - Guikit.Layout.Saturating_Multiply (Root_Selector_Padding (Line_Height), 2)
               else Row_H);
            Toolbar_Icon_Size : constant Natural :=
              Guikit.Layout.Saturating_Add
                (Line_Height,
                  Guikit.Layout.Saturating_Multiply (Files.Rendering.Layouts.Field_Padding (Line_Height), 2));
            --  Uniform across rows (they share Row_Height), so compute once.
            Glyph_Size : constant Natural := Natural'Min (Toolbar_Icon_Size, Inner_H);
            Rows : Overlay_List_Row_Vectors.Vector;

            --  The row's icon as the listing draws it, from its definition, a
            --  favorite's star over it, and the command a row runs, over the row.
            procedure Decorate (Index : Positive) is
               Row     : constant Root_Path_Layout := Root_Rows.Element (Index);
               Row_Pad : constant Natural := Natural'Min (Root_Selector_Padding (Line_Height), Row.Height);
               Glyph_X : constant Natural := Guikit.Layout.Saturating_Add (Row.X, Row_Pad);
               Glyph_Y : constant Natural :=
                 (if Row.Height > Glyph_Size
                  then Guikit.Layout.Saturating_Add (Row.Y, (Row.Height - Glyph_Size) / 2)
                  else Row.Y);
            begin
               if Snapshot.Roots (Positive (Row.Root_Index)).Is_Search then
                  Add_Toolbar_Asset_Icon
                    (Files.Commands.Open_Saved_Search_Command, Glyph_X, Glyph_Y, Glyph_Size,
                     Enabled => True, Overlay => True);
               else
                  Add_Overlay_Asset_Icon
                    (Files.File_Types.Icon_Name (Snapshot.Roots (Positive (Row.Root_Index)).Icon),
                     Glyph_X, Glyph_Y, Glyph_Size);
               end if;
               if Snapshot.Roots (Positive (Row.Root_Index)).Is_Favorite then
                  Add_Favorite_Star (Glyph_X, Glyph_Y, Glyph_Size, Overlay => True);
               end if;
               Add_Command_Tooltip (Row.X, Row.Y, Row.Width, Row.Height, Files.Commands.Open_Selected_Root_Command);
            end Decorate;
         begin
            for Row of Root_Rows loop
               Rows.Append
                 (Overlay_List_Row'(X           => Row.X,
                   Y           => Row.Y,
                   Row_W       => Row.Width,
                   Row_H       => Row.Height,
                   Label       => Snapshot.Roots (Positive (Row.Root_Index)).Label,
                   Description => Snapshot.Roots (Positive (Row.Root_Index)).Path,
                   Selected    => Row.Selected,
                   Enabled     => True,
                   Highlighted => False,
                   Focused     => Row.Selected));
            end loop;

            --  The selected row's accent bar is the list's own; the folder
            --  glyph before each label is the selector's.
            Draw_Overlay_List
              (Rows,
               Region_X           => First_Row.X,
               Region_Y           => First_Row.Y,
               Region_W           => First_Row.Width,
               --  The layout trims the last row to the dropdown; size the
               --  region from the rows themselves so it is not drawn past it.
               Region_H           =>
                 (declare
                    Last_Row : constant Root_Path_Layout := Root_Rows.Last_Element;
                    Bottom   : constant Natural := Guikit.Layout.Saturating_Add (Last_Row.Y, Last_Row.Height);
                  begin (if Bottom > First_Row.Y then Bottom - First_Row.Y else 0)),
               Row_Height         => Row_H,
               Accent             => Border_Color,
               Leading_Icon_Width => Guikit.Layout.Saturating_Add (Glyph_Size, Root_Selector_Padding (Line_Height)),
               Decorate           => Decorate'Access);
         end;
      end if;
      Draw_Close_Button (Root_Selector.Close_Button, Overlay => True);
   end Draw_Root_Selector;
