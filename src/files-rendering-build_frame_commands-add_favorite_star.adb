with Files.Extension_Labels;
separate (Files.Rendering.Build_Frame_Commands)
   procedure Add_Favorite_Star (X, Y, Size : Natural; Overlay : Boolean := False) is
      Star : constant Files.Extension_Labels.Label :=
        Files.Extension_Labels.Label_For
          (To_String (Favorite_Star_Glyph), Size * 3 / 4, Snapshot.Theme_Palette, Accent_Gold_Color);
   begin
      if Star.Width in 1 .. Size and then Star.Height in 1 .. Size
        and then X + Size <= Layout.Width and then Y + Size <= Layout.Height
      then
         Result.Icons.Append
           (Icon_Command'
              (X                => X + (Size - Star.Width) / 2,
               Y                => Y + (Size - Star.Height) / 2,
               Size             => Star.Width,
               Icon_Id          => To_Unbounded_String ("favorite-star"),
               Theme_Name       => To_Unbounded_String (Icon_Theme_Name),
               Thumbnail_Width  => Star.Width,
               Thumbnail_Height => Star.Height,
               Thumbnail_Pixels => Star.Pixels,
               Draw_Width       => Star.Width,
               Draw_Height      => Star.Height,
               Overlay          => Overlay,
               others           => <>));
      end if;
   end Add_Favorite_Star;
