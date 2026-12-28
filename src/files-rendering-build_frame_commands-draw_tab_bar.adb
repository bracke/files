with Files.Rendering.Layouts.Tabs;
separate (Files.Rendering.Build_Frame_Commands)
   --  The tab bar, in every file window: over the
   --  toolbar, the tabs side by side, each with its folder's name and a
   --  close button, then the New Tab button. The shown tab takes the
   --  toolbar's colour and opens onto it, so the path and the fields read as
   --  its own; the others have a colour between it and the bar's, a hovered
   --  one nearer its own, a line under them. Tabs too many for the bar are scrolled by a button at either
   --  end, dimmed when there is nothing further that way. While the shown
   --  tab is dragged, a bar marks where it would go: at the side of the tab
   --  it would take the place of, or under itself when it would go into a
   --  window of its own. Another window's tab dragged here is marked between
   --  the tabs it would come in between.
   procedure Draw_Tab_Bar is
      Bar_Y : constant Natural := Files.Rendering.Layouts.Tab_Bar_Y;
      Bar_H : constant Natural := Files.Rendering.Layouts.Tab_Bar_Rows_Height (Layout);
      Strip : constant Files.Rendering.Layouts.Tabs.Tab_Strip :=
        Files.Rendering.Layouts.Tabs.Strip_Of (Snapshot, Layout);

      --  The bar, the tabs not shown and a hovered one, told apart from each
      --  other and from the toolbar's colour in every theme: in the light
      --  one the bar is the darkest, in the dark ones the lightest.
      Light        : constant Boolean := Snapshot.Theme_Palette = Guikit.Draw.Theme_Light;
      Bar_Fill     : constant Render_Color := (if Light then Border_Color else Hover_Color);
      Tab_Fill     : constant Render_Color := (if Light then Hover_Color else Pane_Color);
      Hovered_Fill : constant Render_Color := (if Light then Pane_Color else Main_Color);

      --  A button's hover and pressed fill, as wide as its place in the bar.
      procedure Draw_Button_Fill (X : Natural; Enabled : Boolean) is
      begin
         if Enabled and then Is_Pressed (X, Bar_Y, Strip.Button_W, Bar_H) then
            Add_Rect (X, Bar_Y, Strip.Button_W, Bar_H - 1, Pressed_Color);
         elsif Enabled and then Is_Hovered (X, Bar_Y, Strip.Button_W, Bar_H) then
            Add_Rect (X, Bar_Y, Strip.Button_W, Bar_H - 1, Tab_Fill);
         end if;
      end Draw_Button_Fill;

      --  A button that scrolls the tabs: a chevron the way it goes.
      procedure Draw_Scroll_Button (X : Natural; Forward : Boolean; Enabled : Boolean; Text_Key : String) is
         Mid_X  : constant Float := Float (X) + Float (Strip.Button_W) / 2.0;
         Mid_Y  : constant Float := Float (Bar_Y) + Float (Bar_H) / 2.0;
         Half_H : constant Float := Float (Line_Height) * 0.24;
         Half_W : constant Float := Float (Line_Height) * 0.12 * (if Forward then 1.0 else -1.0);
         Stroke : constant Float := Float'Max (1.5, Float (Line_Height) * 0.09);
         Color  : constant Render_Color := (if Enabled then Text_Color else Disabled_Text_Color);
      begin
         Draw_Button_Fill (X, Enabled);
         Add_Thick_Segment (Mid_X - Half_W, Mid_Y - Half_H, Mid_X + Half_W, Mid_Y, Stroke, Color);
         Add_Thick_Segment (Mid_X - Half_W, Mid_Y + Half_H, Mid_X + Half_W, Mid_Y, Stroke, Color);
         Add_Tooltip (X, Bar_Y, Strip.Button_W, Bar_H, Text_Key);
         Add_Accessibility_Node
           (Role_Button, X, Bar_Y, Strip.Button_W, Bar_H, Localized (Text_Key), Enabled => Enabled);
      end Draw_Scroll_Button;

      procedure Draw_Tab (Index : Positive) is
         Place   : constant Files.Rendering.Layouts.Tabs.Tab_Place :=
           Files.Rendering.Layouts.Tabs.Place_Of (Strip, Index);
         Shown   : constant Boolean := Index = Snapshot.Active_Tab;
         Hovered : constant Boolean := Is_Hovered (Place.X, Bar_Y, Place.Width, Bar_H);
         Inset   : constant Natural := Layout.Line_Height / 2;
         Text_Y  : constant Natural :=
           Bar_Y + (if Bar_H > Layout.Line_Height then (Bar_H - Layout.Line_Height) / 2 else 0);
         Name    : constant UString := Snapshot.Tab_Names (Index);
         Path    : constant UString :=
           (if Index <= Snapshot.Tab_Paths.Last_Index then Snapshot.Tab_Paths (Index) else Name);
      begin
         if Shown then
            Add_Rect (Place.X, Bar_Y, Place.Width, Bar_H, Toolbar_Color);
         else
            Add_Rect
              (Place.X, Bar_Y, Place.Width, Bar_H - 1,
               (if Hovered then Hovered_Fill else Tab_Fill));
         end if;
         --  A line between tabs.
         if Place.Width > 0 then
            Add_Rect (Place.X + Place.Width - 1, Bar_Y, 1, Bar_H - 1, Border_Color);
         end if;
         Add_Text
           (X      => Place.X + Inset,
            Y      => Text_Y,
            Text_W => (if Place.Close_X > Place.X + Inset * 2 then Place.Close_X - Place.X - Inset * 2 else 0),
            Text_H => Layout.Line_Height,
            Text   => Name,
            Color  => (if Shown then Text_Color else Muted_Text_Color),
            Fit    => True);
         --  The whole path: names are shortened, and two may be alike.
         Add_Tooltip_Text (Place.X, Bar_Y, Place.Width, Bar_H, Path);
         --  Over it, where a press closes the tab (Tabs.Hit_At), what that does.
         Add_Tooltip_Text
           (Place.Close_X, Bar_Y, Place.Close_Width, Bar_H, Command_Label (Files.Commands.Close_Tab_Command));
         Add_Accessibility_Node
           (Role_Tab, Place.X, Bar_Y, Place.Width, Bar_H, Name, Path, Selected => Shown);
         if Snapshot.Tab_Drag_Joins then
            if Index = Snapshot.Tab_Drag_Target then
               Add_Rect (Place.X, Bar_Y, 3, Bar_H, Selection_Color);
            elsif Index = Strip.Count and then Snapshot.Tab_Drag_Target > Index and then Place.Width > 3 then
               Add_Rect (Place.X + Place.Width - 3, Bar_Y, 3, Bar_H, Selection_Color);
            end if;
         elsif Index = Snapshot.Tab_Drag_Target and then Index /= Snapshot.Active_Tab then
            Add_Rect
              ((if Index > Snapshot.Active_Tab and then Place.Width > 3 then Place.X + Place.Width - 3
                else Place.X), Bar_Y, 3, Bar_H, Selection_Color);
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
      end Draw_Tab;
   begin
      if Bar_H = 0 or else Strip.Count = 0 then
         return;
      end if;
      Add_Rect (0, Bar_Y, Width, Bar_H, Bar_Fill);
      Add_Rect (0, Bar_Y + Bar_H - 1, Width, 1, Border_Color);
      Add_Accessibility_Node (Role_Tab_List, 0, Bar_Y, Width, Bar_H, Localized ("accessibility.tabs"));
      if Strip.Scrolls then
         Draw_Scroll_Button (0, Forward => False, Enabled => Strip.First > 1, Text_Key => "tabs.earlier");
         if Strip.Button_W > 0 then
            Add_Rect (Strip.Left - 1, Bar_Y, 1, Bar_H - 1, Border_Color);
         end if;
      end if;
      for Index in Strip.First .. Strip.First + Strip.Shown - 1 loop
         Draw_Tab (Index);
      end loop;
      if Strip.Scrolls then
         Draw_Scroll_Button
           (Strip.Later_X, Forward => True, Enabled => Strip.First + Strip.Shown - 1 < Strip.Count,
            Text_Key => "tabs.later");
      end if;
      declare
         Icon : constant Natural := Natural'Min (Strip.Button_W, Layout.Line_Height);
      begin
         Draw_Button_Fill (Strip.New_X, Enabled => True);
         Add_Toolbar_Asset_Icon
           (Files.Commands.New_Tab_Command, Strip.New_X + (Strip.Button_W - Icon) / 2,
            Bar_Y + (if Bar_H > Icon then (Bar_H - Icon) / 2 else 0), Icon, Enabled => True);
         Add_Command_Tooltip (Strip.New_X, Bar_Y, Strip.Button_W, Bar_H, Files.Commands.New_Tab_Command);
         Add_Accessibility_Node
           (Role_Button, Strip.New_X, Bar_Y, Strip.Button_W, Bar_H,
            Command_Label (Files.Commands.New_Tab_Command),
            Localized (Files.Commands.Description_Key (Files.Commands.New_Tab_Command)));
      end;
   end Draw_Tab_Bar;
