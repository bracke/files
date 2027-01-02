with Files.Rendering.Overlay_Glyphs;
separate (Files.Rendering.Build_Frame_Commands)
   procedure Add_Toolbar_Asset_Icon
     (Id      : Files.Commands.Registered_Command_Id;
      X       : Natural;
      Y       : Natural;
      Size    : Natural;
      Enabled : Boolean;
      Overlay : Boolean := False)
   is
      Draw_Size  : constant Natural :=
        Natural'Min
          (Size,
           Natural'Min
             (Clipped_Size (X, Size, Layout.Width),
              Clipped_Size (Y, Size, Layout.Height)));
      Icon_Name : constant String :=
        (case Id is
           when Files.Commands.Toggle_Folder_Tree_Command => "toolbar-tree",
           when Files.Commands.Toggle_Search_Bar_Command => "toolbar-search-options",
           when Files.Commands.Save_Search_Command => "toolbar-keep",
           when Files.Commands.Clear_Filter_Command => "toolbar-reset",
           when Files.Commands.Navigate_Home_Command => "toolbar-home",
           when Files.Commands.Navigate_Back_Command | Files.Commands.Previous_Preview_Page_Command => "toolbar-back",
           when Files.Commands.Navigate_Forward_Command | Files.Commands.Next_Preview_Page_Command => "toolbar-forward",
           when Files.Commands.Navigate_Parent_Command => "toolbar-parent",
           when Files.Commands.Create_File_Command | Files.Commands.New_Tab_Command => "toolbar-create",
           when Files.Commands.Delete_Selected_Items_Command => "toolbar-delete",
           when Files.Commands.Open_Selected_Items_Command => "toolbar-open-outside",
           when Files.Commands.Print_Preview_Command => "toolbar-print",
           when Files.Commands.Toggle_Preview_Playback_Command =>
             (if Snapshot.Quick_Look.Sound.Playing then "toolbar-pause" else "toolbar-play"),
           when Files.Commands.Toggle_Subtitles_Command => "toolbar-subtitles",
           when Files.Commands.Toggle_Play_On_Command => "toolbar-play-on",
           when Files.Commands.Cycle_Song_Repeat_Command =>
             (if Snapshot.Quick_Look.Sound.Repeats in Files.Sound_Types.Repeat_Song then "toolbar-repeat-one"
              else "toolbar-repeat"),
           when Files.Commands.Toggle_Shuffle_Command => "toolbar-shuffle",
           when Files.Commands.Toggle_Full_Screen_Command => "toolbar-full-screen",
           when Files.Commands.Toggle_Preview_Full_Size_Command => "toolbar-full-size",
           when Files.Commands.Open_Saved_Search_Command => "saved-search",
           when others => "unknown");
      Asset     : constant Icon_Asset := Parsed_Icon_Asset (Icon_Name, Icon_Theme_Name);
      Color     : constant Render_Color := (if Enabled then Text_Color else Disabled_Text_Color);

      --  A toolbar glyph is one colour, whatever role its shapes name.
      function Glyph_Color (Role : Icon_Asset_Color_Role) return Render_Color is
         pragma Unreferenced (Role);
      begin
         return Color;
      end Glyph_Color;
   begin
      if Draw_Size = 0 then
         return;
      end if;

      --  The overlay layer has no triangles: a picture of the glyph there.
      if Overlay then
         Result.Icons.Append
           (Files.Rendering.Overlay_Glyphs.Overlay_Glyph
              (Icon_Name, X, Y, Draw_Size, Enabled, Snapshot.Icon_Theme, Snapshot.Theme_Palette));
         return;
      end if;

      --  Drawn just below as triangles and rectangles: the command only
      --  records where the icon is, so the backend does not draw it again.
      Result.Icons.Append
        ((Asset_Icon_Command (Icon_Name, X, Y, Draw_Size, Overlay => False) with delta Class => Placed_Icon));

      --  Drawn here at sub-pixel precision, so the edges of a small glyph
      --  read as smoothly as the favourite star beside it.
      if Asset.Valid then
         Add_Asset_Shapes (Asset, X, Y, Draw_Size, Precise => True, Color_Of => Glyph_Color'Access);
      end if;
   end Add_Toolbar_Asset_Icon;
