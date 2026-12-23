separate (Files.Rendering.Build_Frame_Commands)
   procedure Add_Toolbar_Asset_Icon
     (Id      : Files.Commands.Registered_Command_Id;
      X       : Natural;
      Y       : Natural;
      Size    : Natural;
      Enabled : Boolean)
   is
      Draw_Size  : constant Natural :=
        Natural'Min
          (Size,
           Natural'Min
             (Clipped_Size (X, Size, Layout.Width),
              Clipped_Size (Y, Size, Layout.Height)));
      Icon_Name : constant String :=
        (case Id is
           when Files.Commands.Navigate_Home_Command => "toolbar-home",
           when Files.Commands.Navigate_Back_Command => "toolbar-back",
           when Files.Commands.Navigate_Forward_Command => "toolbar-forward",
           when Files.Commands.Navigate_Parent_Command => "toolbar-parent",
           when Files.Commands.Create_File_Command | Files.Commands.New_Tab_Command => "toolbar-create",
           when Files.Commands.Delete_Selected_Items_Command => "toolbar-delete",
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
