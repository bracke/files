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

      --  The asset drawn: a thumbnail's frame while its pixels are shown,
      --  otherwise the item's own icon.
      function Drawn_Asset return Icon_Asset is
         Frame : constant Icon_Asset :=
           (if Thumbnail then Parsed_Icon_Asset (Files.File_Types.Thumbnail_Icon_Name, Icon_Theme_Name)
            else (others => <>));
      begin
         return (if Frame.Valid then Frame else Parsed_Icon_Asset (Icon_Name, Icon_Theme_Name));
      end Drawn_Asset;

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

      --  Every icon has a compiled-in definition (Application.Icon_Assets
      --  serves it when the bundled file is missing or broken), so one that
      --  still does not parse is drawn as nothing rather than guessed at.
      declare
         Asset : constant Icon_Asset := Drawn_Asset;
      begin
         if Asset.Valid then
            Add_Asset_Shapes (Asset, X, Y, Draw_Size, Precise => False, Color_Of => Asset_Color'Access);
         end if;
      end;
   end Add_Icon;
