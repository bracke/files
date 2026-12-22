separate (Files.Rendering.Build_Frame_Commands)
   --  M changed, A added, U new and not added (untracked), C in conflict,
   --  I ignored: git's own letters, in the window's ground colour on git's
   --  colours (amber, green, red, and grey for what git leaves out). Drawn as the extension tab is, on the
   --  overlay layer above the icon, and hidden as it is under a menu.
   procedure Add_Git_Badge (Item : Item_Snapshot; X, Y, Size : Natural) is
      use type Files.Types.Git_Mark;

      Letter : constant String :=
        (case Item.Git is
            when Files.Types.No_Git_Mark    => "",
            when Files.Types.Git_Ignored    => "I",
            when Files.Types.Git_Untracked  => "U",
            when Files.Types.Git_Added      => "A",
            when Files.Types.Git_Modified   => "M",
            when Files.Types.Git_Conflicted => "C");
      Color  : constant Render_Color :=
        (case Item.Git is
            when Files.Types.Git_Modified                         => Accent_Yellow_Color,
            when Files.Types.Git_Added | Files.Types.Git_Untracked => Accent_Green_Color,
            when Files.Types.Git_Conflicted                       => Accent_Red_Color,
            when others                                           => Muted_Text_Color);
      --  The letter about half the icon high, never taller than a line's
      --  three quarters: in the details list's row-high icon too.
      Text_H : constant Natural :=
        Natural'Max (1, Natural'Min (Size / 2, Guikit.Layout.Saturating_Multiply (Line_Height, 3) / 4));
      Pad    : constant Natural := Natural'Max (1, Text_H / 6);
   begin
      if Letter = "" or else Size = 0 then
         return;
      end if;
      declare
         Lbl    : constant Files.Extension_Labels.Label :=
           Files.Extension_Labels.Label_For (Letter, Text_H, Snapshot.Theme_Palette, Ink => Canvas_Color);
         Band_W : constant Natural := Guikit.Layout.Saturating_Add (Lbl.Width, 2 * Pad);
         Band_H : constant Natural := Guikit.Layout.Saturating_Add (Lbl.Height, 2 * Pad);
         Main_Right  : constant Natural :=
           Natural'Min (Layout.Width, Guikit.Layout.Saturating_Add (Layout.Main_X, Layout.Main_Width));
         Main_Bottom : constant Natural :=
           Natural'Min (Layout.Height, Guikit.Layout.Saturating_Add (Layout.Main_Y, Layout.Main_Height));
         Raw_Y  : constant Natural := Guikit.Layout.Saturating_Add (Y, (if Size > Band_H then Size - Band_H else 0));
      begin
         if Lbl.Width = 0 or else Band_W > Layout.Main_Width or else Band_H > Layout.Main_Height
           or else Main_Right < Band_W or else Main_Bottom < Band_H
         then
            return;
         end if;
         declare
            Band_X : constant Natural := Natural'Max (Layout.Main_X, Natural'Min (X, Main_Right - Band_W));
            Band_Y : constant Natural := Natural'Max (Layout.Main_Y, Natural'Min (Raw_Y, Main_Bottom - Band_H));
         begin
            Add_Overlay_Rect (Band_X, Band_Y, Band_W, Band_H, Color);
            Result.Icons.Append
              (Icon_Command'
                 (X                => Guikit.Layout.Saturating_Add (Band_X, Pad),
                  Y                => Guikit.Layout.Saturating_Add (Band_Y, Pad),
                  Size             => Lbl.Width,
                  Icon_Id          => To_Unbounded_String ("gitlabel:" & Letter),
                  Theme_Name       => To_Unbounded_String (Icon_Theme_Name),
                  Thumbnail_Width  => Lbl.Width,
                  Thumbnail_Height => Lbl.Height,
                  Thumbnail_Pixels => Lbl.Pixels,
                  Overlay          => True,
                  Draw_Width       => Lbl.Width,
                  Draw_Height      => Lbl.Height,
                  others           => <>));
            Badges.Append
              (Badge_Place'
                 (Rect => Positive (Result.Overlay_Rectangles.Length), Icon => Positive (Result.Icons.Length)));
         end;
      end;
   end Add_Git_Badge;
