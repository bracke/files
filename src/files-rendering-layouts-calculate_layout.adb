with Files.Rendering.Layouts.Search_Bar;
separate (Files.Rendering.Layouts)
   function Calculate_Layout
     (Snapshot    : View_Snapshot;
      Width       : Natural;
      Height      : Natural;
      Line_Height : Positive)
      return Layout_Metrics
   is
      --  The settings' own window has neither bar: the pane is all of it
      --  (Settings_Pane_Region). A preview's has both, the panel between them
      --  (Dialogs.Calculate_Quick_Look_Layout).
      Toolbar    : constant Natural := (if Snapshot.Settings_Window then 0 else Toolbar_Height (Line_Height));
      Bottom     : constant Natural := (if Snapshot.Settings_Window then 0 else Bottom_Bar_Height (Line_Height));
      --  With more than one tab, their bar over the toolbar, and the search bar,
      --  while it is shown, under it.
      Tabs       : constant Natural := Tabs_Height (Snapshot, Line_Height);
      Above      : constant Natural :=
        Guikit.Layout.Saturating_Add
          (Guikit.Layout.Saturating_Add (Toolbar, Tabs), Search_Bar.Height_Of (Snapshot, Width, Line_Height));
      Used_Y     : constant Natural := Guikit.Layout.Saturating_Add (Above, Bottom);
      Main_H     : constant Natural := (if Height > Used_Y then Height - Used_Y else 0);
      --  A quarter-width pane is too narrow for ordinary metadata at the
      --  default window size (dates and short prose wrap after only a handful
      --  of words). Prefer sixteen text rows' worth of width while retaining
      --  at least half of the window for the file view on compact windows.
      Pane_W     : constant Natural :=
        (if not Snapshot.Info_Pane_Open
         then 0
         else Natural'Min
           (Width / 2,
            Natural'Max (Width / 4, Guikit.Layout.Saturating_Multiply (Line_Height, 16))));
      Beside_W   : constant Natural := (if Width > Pane_W then Width - Pane_W else 0);
      --  The folder tree takes the view's left side rather than covering it,
      --  so nothing in the view can be selected unseen beneath it: a quarter
      --  of the window or sixteen rows' worth, at most half what is left.
      Tree_W     : constant Natural :=
        (if not Snapshot.Tree_Panel_Open
         then 0
         else Natural'Min
           (Beside_W / 2,
            Natural'Max (Width / 4, Guikit.Layout.Saturating_Multiply (Line_Height, 16))));
      Main_W     : constant Natural := Beside_W - Tree_W;
      Command_W  : constant Natural := Scaled_Down (Width, 8, 10);
      Command_H  : constant Natural := Scaled_Down (Height, 8, 10);
      Command_X  : constant Natural := Centered (Width, Command_W);
      Command_Y  : constant Natural :=
        (if Height > Command_H then Natural'Min (Line_Height, Height - Command_H) else 0);
   begin
      return
        (Width             => Width,
         Height            => Height,
         Toolbar_Height    => Toolbar,
         Bottom_Bar_Height => Bottom,
         Main_X            => Tree_W,
         Main_Y            => Above,
         Main_Width        => Main_W,
         Main_Height       => Main_H,
         Info_Pane_Width   => Pane_W,
         Command_X         => Command_X,
         Command_Y         => Command_Y,
         Command_Width     => Command_W,
         Command_Height    => Command_H,
         Line_Height       => Line_Height);
   end Calculate_Layout;
