separate (Files.Rendering.Build_Frame_Commands)
   procedure Add_Icon
     (Item : Item_Snapshot;
      X    : Natural;
      Y    : Natural;
      Size : Natural;
      Use_Thumbnail : Boolean := False;
      Overlay       : Boolean := False;
      Thumbnail_Room : Natural := 0)
   is
      use type Files.File_Types.Icon_Kind;
      use type Files.Types.Git_Mark;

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
      --  by shape: archives yellow, sound purple, PDFs red,
      --  spreadsheets green, source, settings and film blue; the rest keep the selection's blue.
      Accent     : constant Render_Color :=
        (if Item.Kind = Files.Types.Executable_Item or else Icon = Files.File_Types.Ada_Icon
         then Icon_Program_Color
         else
           (case Icon is
               when Files.File_Types.Folder_Icon
                  | Files.File_Types.Empty_Folder_Icon => Icon_Folder_Back_Color,
               when Files.File_Types.Archive_Icon     => Accent_Yellow_Color,
               when Files.File_Types.Audio_Icon       => Accent_Purple_Color,
               when Files.File_Types.Pdf_Icon | Files.File_Types.Calendar_Icon
                  | Files.File_Types.Contact_Icon => Accent_Red_Color,
               when Files.File_Types.Spreadsheet_Icon | Files.File_Types.Database_Icon
                  | Files.File_Types.Library_Icon => Accent_Green_Color,
               when Files.File_Types.Package_Icon     => Accent_Yellow_Color,
               when Files.File_Types.Presentation_Icon => Accent_Red_Color,
               when Files.File_Types.Model_Icon | Files.File_Types.Ai_Model_Icon
                  | Files.File_Types.Css_Icon => Accent_Purple_Color,
               when Files.File_Types.Svg_Icon | Files.File_Types.Certificate_Icon => Accent_Yellow_Color,
               when Files.File_Types.Code_Icon | Files.File_Types.Email_Icon | Files.File_Types.Settings_Icon
                  | Files.File_Types.Ebook_Icon | Files.File_Types.Font_Icon | Files.File_Types.Html_Icon
                  | Files.File_Types.Video_Icon | Files.File_Types.Disk_Image_Icon
                  | Files.File_Types.Subtitles_Icon | Files.File_Types.Drawing_Icon =>
                  Accent_Blue_Color,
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
                    and then Icon in Files.File_Types.Folder_Icon | Files.File_Types.Empty_Folder_Icon
                  then Icon_Folder_Paper_Color
                  elsif not Thumbnail
                    and then Icon in Files.File_Types.Text_Icon | Files.File_Types.Markdown_Icon
                                   | Files.File_Types.Ada_Icon | Files.File_Types.Executable_Icon
                                   | Files.File_Types.Archive_Icon .. Files.File_Types.Unknown_Icon
                  then Main_Color
                  else Border_Color);
            when Icon_Asset_Muted =>
               return Muted_Text_Color;
            when Icon_Asset_Second =>
               return Accent_Yellow_Color;
         end case;
      end Asset_Color;

      --  A thumbnail keeps its proportions: fitted into a box as high as
      --  the icon and as wide as Thumbnail_Room (the cell's width; the
      --  icon's when that is narrower), centred on the icon, rather than
      --  stretched to fill it. A wide picture so uses the cell's width, as
      --  other file managers draw it (0 by 0: it fills the icon's square).
      Thumb_W : constant Natural := (if Use_Thumbnail then Item.Thumbnail_Width else 0);
      Thumb_H : constant Natural := (if Use_Thumbnail then Item.Thumbnail_Height else 0);
      --  The box leaves room for the line around the picture, so that a
      --  thumbnail with its line ends where an icon does.
      Line    : constant Natural := (if Thumbnail and then Draw_Size > 2 then 1 else 0);
      Box_H   : constant Natural := Draw_Size - 2 * Line;
      Box_W   : constant Natural :=
        (if Thumbnail and then Thumbnail_Room > Draw_Size then Thumbnail_Room else Draw_Size) - 2 * Line;
      --  Whether the picture is wider than the box: then its width is the box's.
      Wider   : constant Boolean := Thumb_H > 0 and then Thumb_W * Box_H >= Thumb_H * Box_W;
      Fit_W   : constant Natural :=
        (if Thumb_W = 0 or else Thumb_H = 0 then (if Thumbnail then Box_H else 0)
         elsif Line = 0 and then Thumb_W = Thumb_H and then Box_W = Draw_Size then 0
         elsif Wider then Box_W
         else Positive'Max (1, Thumb_W * Box_H / Thumb_H));
      Fit_H   : constant Natural :=
        (if Fit_W = 0 then 0
         elsif Wider then Positive'Max (1, Thumb_H * Box_W / Thumb_W)
         else Box_H);
      --  Where the picture starts: centred on the icon, and never left of
      --  the window.
      function Centred (At_X, Width : Natural) return Natural is
        (if At_X + Draw_Size / 2 > Width / 2 then At_X + Draw_Size / 2 - Width / 2 else 0);

      --  Where a thumbnail's picture is drawn, or the icon.
      Picture_W : constant Natural := (if Thumbnail and then Fit_W > 0 then Fit_W else Draw_Size);
      Picture_H : constant Natural := (if Thumbnail and then Fit_H > 0 then Fit_H else Draw_Size);
      Picture_X : constant Natural := (if Thumbnail then Centred (X, Picture_W) else X);
      Picture_Y : constant Natural := Y + (Draw_Size - Picture_H) / 2;

      procedure Add_Extension_Badge is separate;
      --  The item's git state (Files.File_System.Git_Marks) as a round mark
      --  at the bottom-left of its icon.
      procedure Add_Git_Mark is separate;
      procedure Add_Atlas_Tile is separate;
   begin
      if Draw_Size = 0 then
         return;
      end if;

      Add_Extension_Badge;
      Add_Git_Mark;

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
         if Picture_X > 0 and then Picture_Y > 0 then
            Add_Border (Picture_X - 1, Picture_Y - 1, Picture_W + 2, Picture_H + 2, Border_Color);
         end if;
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
