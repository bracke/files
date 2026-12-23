separate (Files.Rendering.Build_Frame_Commands)
   --  The tab bar, while the window has more than one tab: over the
   --  toolbar, the tabs side by side, each with its folder's name and a
   --  close button. The shown tab takes the toolbar's colour and opens onto
   --  it, so the path and the fields read as its own; the others stand
   --  apart, a hovered one less so, a line under them. While the shown
   --  tab is dragged, a bar marks where it would go: at the side of the tab
   --  it would take the place of, or under itself when it would go into a
   --  window of its own.
   procedure Draw_Tab_Bar is
      Bar_Y : constant Natural := Files.Rendering.Layouts.Tab_Bar_Y;
      Bar_H : constant Natural := Files.Rendering.Layouts.Tab_Bar_Rows_Height (Layout);
      Count : constant Natural := Natural (Snapshot.Tab_Names.Length);
   begin
      if Bar_H = 0 or else Count < 2 then
         return;
      end if;
      Add_Rect (0, Bar_Y, Width, Bar_H, Hover_Color);
      Add_Rect (0, Bar_Y + Bar_H - 1, Width, 1, Border_Color);
      Add_Accessibility_Node (Role_Tab_List, 0, Bar_Y, Width, Bar_H, Localized ("accessibility.tabs"));
      for Index in 1 .. Count loop
         declare
            Place   : constant Files.Rendering.Layouts.Tab_Place :=
              Files.Rendering.Layouts.Tab_Place_Of (Layout, Count, Index);
            Shown   : constant Boolean := Index = Snapshot.Active_Tab;
            Hovered : constant Boolean :=
              Has_Hover and then Hover_Y >= Bar_Y and then Hover_Y < Bar_Y + Bar_H
              and then Hover_X >= Place.X and then Hover_X < Place.X + Place.Width;
            Inset   : constant Natural := Layout.Line_Height / 2;
            Text_Y  : constant Natural :=
              Bar_Y + (if Bar_H > Layout.Line_Height then (Bar_H - Layout.Line_Height) / 2 else 0);
            Name    : constant UString := Snapshot.Tab_Names (Index);
         begin
            if Shown then
               Add_Rect (Place.X, Bar_Y, Place.Width, Bar_H, Toolbar_Color);
            elsif Hovered then
               Add_Rect (Place.X, Bar_Y, Place.Width, Bar_H - 1, Pane_Color);
            end if;
            --  A line between tabs.
            Add_Rect (Place.X + Place.Width - 1, Bar_Y, 1, Bar_H - 1, Border_Color);
            Add_Text
              (X      => Place.X + Inset,
               Y      => Text_Y,
               Text_W => (if Place.Close_X > Place.X + Inset * 2 then Place.Close_X - Place.X - Inset * 2 else 0),
               Text_H => Layout.Line_Height,
               Text   => Name,
               Color  => (if Shown then Text_Color else Muted_Text_Color),
               Fit    => True);
            Add_Accessibility_Node
              (Role_Tab, Place.X, Bar_Y, Place.Width, Bar_H, Name, Selected => Shown);
            if Index = Snapshot.Tab_Drag_Target and then Index /= Snapshot.Active_Tab then
               Add_Rect
                 ((if Index > Snapshot.Active_Tab then Place.X + Place.Width - 3 else Place.X), Bar_Y, 3, Bar_H,
                  Selection_Color);
            elsif Shown and then Snapshot.Tab_Drag_Window then
               Add_Rect (Place.X, Bar_Y + Bar_H - 3, Place.Width, 3, Selection_Color);
            end if;
            if Shown or else Hovered then
               Draw_Close_Button
                 ((Visible => True,
                   X       => Place.Close_X,
                   Y       => Bar_Y + (if Bar_H > Place.Close_Width then (Bar_H - Place.Close_Width) / 2 else 0),
                   Width   => Place.Close_Width,
                   Height  => Place.Close_Width),
                  Overlay => False);
            end if;
         end;
      end loop;
   end Draw_Tab_Bar;
