with Files.Rendering.Glyph_Pictures;
separate (Files.Rendering.Build_Frame_Commands.Add_Icon)
   --  A pencil for changed, a plus for new (in a ring until it is added), a
   --  minus for ignored, an exclamation mark for a conflict, on git's
   --  colours. Drawn as the extension tab is, on the overlay layer above the
   --  icon, and hidden as it is under a menu. Its disc lies in the
   --  corner of the icon's square, whatever the shape in it (a page, a
   --  folder, a wide or a flat thumbnail), so a view's marks stand in line.
   procedure Add_Git_Mark is
      use Files.Rendering.Glyph_Pictures;

      Symbol : constant Mark_Symbol :=
        (case Item.Git is
            when Files.Types.No_Git_Mark | Files.Types.Git_Ignored => Minus,
            when Files.Types.Git_Untracked                         => Outlined_Plus,
            when Files.Types.Git_Added                             => Plus,
            when Files.Types.Git_Modified                          => Pencil,
            when Files.Types.Git_Conflicted                        => Exclamation);
      Color  : constant Render_Color :=
        (case Item.Git is
            when Files.Types.Git_Modified                          => Accent_Yellow_Color,
            when Files.Types.Git_Added | Files.Types.Git_Untracked => Accent_Green_Color,
            when Files.Types.Git_Conflicted                        => Accent_Red_Color,
            when others                                            => Muted_Text_Color);

      function Rgb (Role : Render_Color) return Guikit.Draw.Icon_Rgb is
        (Guikit.Draw.Icon_Rgb_For (Role, Snapshot.Theme_Palette));

      function Brightness (Role : Render_Color) return Natural is
        (Natural (Rgb (Role).R) * 3 + Natural (Rgb (Role).G) * 6 + Natural (Rgb (Role).B));

      --  The symbol in the text's colour or the ground's, whichever stands
      --  out more on the disc.
      Ink    : constant Render_Color :=
        (if abs (Brightness (Text_Color) - Brightness (Color)) > abs (Brightness (Canvas_Color) - Brightness (Color))
         then Text_Color else Canvas_Color);

      --  About a line of text high on a large icon, over half as high as a
      --  row's icon.
      Disc   : constant Natural :=
        (if Use_Thumbnail
         then Natural'Min (Draw_Size / 3, Guikit.Layout.Saturating_Multiply (Line_Height, 11) / 10)
         else Guikit.Layout.Saturating_Multiply (Draw_Size, 5) / 8);
      Ring   : constant Positive := Natural'Max (1, (Disc + 4) / 8);
      Side   : constant Positive := Disc + 2 * Ring;

      Main_Right  : constant Natural :=
        Natural'Min (Layout.Width, Guikit.Layout.Saturating_Add (Layout.Main_X, Layout.Main_Width));
      Main_Bottom : constant Natural :=
        Natural'Min (Layout.Height, Guikit.Layout.Saturating_Add (Layout.Main_Y, Layout.Main_Height));
   begin
      if Item.Git = Files.Types.No_Git_Mark or else Overlay or else Disc < 4
        or else Side > Layout.Main_Width or else Side > Layout.Main_Height
        or else Main_Right < Side or else Main_Bottom < Side
      then
         return;
      end if;
      declare
         Raw_Y : constant Natural := Guikit.Layout.Saturating_Add (Y, Draw_Size + Ring);
         Top   : constant Natural := (if Raw_Y > Side then Raw_Y - Side else 0);
      begin
         --  In the row cut off at the view's end it stays at its icon.
         if Top >= Triangles_To then
            return;
         end if;
         Result.Icons.Append
           (Icon_Command'
              (X                =>
                 Natural'Max
                   (Layout.Main_X, Natural'Min ((if X > Ring then X - Ring else 0), Main_Right - Side)),
               Y                =>
                 (if Triangles_To < Natural'Last then Top
                  else Natural'Max (Layout.Main_Y, Natural'Min (Top, Main_Bottom - Side))),
               Size             => Side,
               Icon_Id          => To_Unbounded_String ("gitmark:" & Item.Git'Image),
               Theme_Name       => To_Unbounded_String (Icon_Theme_Name),
               Thumbnail_Width  => Side,
               Thumbnail_Height => Side,
               Thumbnail_Pixels => Mark_Picture (Symbol, Disc, Ring, Rgb (Color), Rgb (Ink), Rgb (Main_Color)),
               Overlay          => True,
               Draw_Width       => Side,
               Draw_Height      => Side,
               others           => <>));
         Badges.Append (Badge_Place'(Rect => 0, Icon => Positive (Result.Icons.Length)));
      end;
   end Add_Git_Mark;
