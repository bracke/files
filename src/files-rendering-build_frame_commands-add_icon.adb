separate (Files.Rendering.Build_Frame_Commands)
   procedure Add_Icon
     (Item : Item_Snapshot;
      X    : Natural;
      Y    : Natural;
      Size : Natural;
      Use_Thumbnail : Boolean := False;
      Overlay       : Boolean := False)
   is
      use type Files.File_Types.Icon_Kind;

      Base_Color : constant Render_Color := Icon_Color (Item.Kind);
      --  The icon was resolved when the snapshot was built: this draws it.
      Icon       : constant Files.File_Types.Icon_Kind := Item.Icon;
      Icon_Name  : constant String := Files.File_Types.Icon_Name (Icon);
      Thumbnail  : constant Boolean :=
        Use_Thumbnail and then Item.Thumbnail_Available and then Length (Item.Thumbnail_Path) > 0;
      Draw_Size  : constant Natural :=
        Natural'Min
          (Size,
           Natural'Min
             (Clipped_Size (X, Size, Layout.Width),
              Clipped_Size (Y, Size, Layout.Height)));
      --  A kind's own colour, so a listing can be read by colour as well as
      --  by shape: archives yellow, sound purple, film and PDFs red,
      --  spreadsheets green; the rest keep the selection's blue.
      Accent     : constant Render_Color :=
        (if Item.Kind = Files.Types.Executable_Item or else Icon = Files.File_Types.Ada_Icon
         then Icon_Program_Color
         else
           (case Icon is
               when Files.File_Types.Archive_Icon     => Accent_Yellow_Color,
               when Files.File_Types.Audio_Icon       => Accent_Purple_Color,
               when Files.File_Types.Video_Icon       => Accent_Red_Color,
               when Files.File_Types.Pdf_Icon         => Accent_Red_Color,
               when Files.File_Types.Spreadsheet_Icon => Accent_Green_Color,
               when others                            => Selection_Color));

      function Asset_Color (Role : Icon_Asset_Color_Role) return Render_Color is
      begin
         case Role is
            when Icon_Asset_Base =>
               return Base_Color;
            when Icon_Asset_Accent =>
               return Accent;
            when Icon_Asset_Border =>
               --  What is drawn on a page -- its lines of text, a table's
               --  grid -- is cut out of it in the list's own colour: the
               --  border grey on the page's grey did not show at the size
               --  of a row. A thumbnail's frame keeps the border colour.
               return
                 (if not Thumbnail
                    and then Icon in Files.File_Types.Text_Icon | Files.File_Types.Markdown_Icon
                                   | Files.File_Types.Ada_Icon | Files.File_Types.Executable_Icon
                                   | Files.File_Types.Archive_Icon .. Files.File_Types.Unknown_Icon
                  then Main_Color
                  else Border_Color);
            when Icon_Asset_Muted =>
               return Muted_Text_Color;
         end case;
      end Asset_Color;

      --  A thumbnail keeps its proportions: fitted into the icon's
      --  square and centred in it, rather than stretched to fill it
      --  (0 by 0: it is square and fills it).
      Thumb_W : constant Natural := (if Use_Thumbnail then Item.Thumbnail_Width else 0);
      Thumb_H : constant Natural := (if Use_Thumbnail then Item.Thumbnail_Height else 0);
      Longest : constant Natural := Natural'Max (Thumb_W, Thumb_H);
      Fit_W   : constant Natural :=
        (if Longest = 0 or else Thumb_W = Thumb_H then 0
         else Positive'Max (1, Thumb_W * Draw_Size / Longest));
      Fit_H   : constant Natural :=
        (if Longest = 0 or else Thumb_W = Thumb_H then 0
         else Positive'Max (1, Thumb_H * Draw_Size / Longest));

      procedure Add_Extension_Badge is separate;
      procedure Add_Atlas_Tile is separate;
   begin
      if Draw_Size = 0 then
         return;
      end if;

      Add_Extension_Badge;

      --  A thumbnail's pixels and an overlay icon go to the atlas.
      if Overlay or else Thumbnail then
         Add_Atlas_Tile;
      end if;

      --  Overlay icons are rasterized from the same asset, but must not
      --  also emit their vectors into the base rectangle/triangle layer or
      --  background content would paint over the drag preview.
      if Overlay then
         return;
      end if;

      --  A thumbnail's frame is a line around the picture as it is drawn,
      --  whatever its shape. The frame icon is a square, and stood out
      --  above and below a wide picture (or beside a tall one) while the
      --  picture reached past it on the other two sides.
      if Thumbnail then
         declare
            Picture_W : constant Natural := (if Fit_W > 0 then Fit_W else Draw_Size);
            Picture_H : constant Natural := (if Fit_H > 0 then Fit_H else Draw_Size);
            Picture_X : constant Natural := X + (Draw_Size - Picture_W) / 2;
            Picture_Y : constant Natural := Y + (Draw_Size - Picture_H) / 2;
         begin
            if Picture_X > 0 and then Picture_Y > 0 then
               Add_Border (Picture_X - 1, Picture_Y - 1, Picture_W + 2, Picture_H + 2, Border_Color);
            end if;
         end;
         return;
      end if;

      --  Every icon has a compiled-in definition (Application.Icon_Assets
      --  serves it when the bundled file is missing or broken), so one that
      --  still does not parse is drawn as nothing rather than guessed at.
      declare
         Asset : constant Icon_Asset := Parsed_Icon_Asset (Icon_Name, Icon_Theme_Name);
      begin
         if Asset.Valid then
            Add_Asset_Shapes (Asset, X, Y, Draw_Size, Precise => False, Color_Of => Asset_Color'Access);
         end if;
      end;
   end Add_Icon;
