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
           when Files.Commands.Navigate_Home_Command => "toolbar-home",
           when Files.Commands.Navigate_Back_Command | Files.Commands.Previous_Preview_Page_Command => "toolbar-back",
           when Files.Commands.Navigate_Forward_Command | Files.Commands.Next_Preview_Page_Command => "toolbar-forward",
           when Files.Commands.Navigate_Parent_Command => "toolbar-parent",
           when Files.Commands.Create_File_Command | Files.Commands.New_Tab_Command => "toolbar-create",
           when Files.Commands.Delete_Selected_Items_Command => "toolbar-delete",
           when Files.Commands.Open_Selected_Items_Command => "toolbar-open-outside",
           when Files.Commands.Print_Preview_Command => "toolbar-print",
           when Files.Commands.Toggle_Full_Screen_Command => "toolbar-full-screen",
           when Files.Commands.Toggle_Preview_Full_Size_Command => "toolbar-full-size",
           when others => "unknown");
      Asset     : constant Icon_Asset := Parsed_Icon_Asset (Icon_Name, Icon_Theme_Name);
      Color     : constant Render_Color := (if Enabled then Text_Color else Disabled_Text_Color);

      --  A toolbar glyph is one colour, whatever role its shapes name.
      function Glyph_Color (Role : Icon_Asset_Color_Role) return Render_Color is
         pragma Unreferenced (Role);
      begin
         return Color;
      end Glyph_Color;

      --  The glyph on the overlay layer, which has no triangles: filled a row
      --  of pixels at a time, a pixel being in it when its middle is.
      procedure Fill_In_Overlay is
         function Grid (Pixel : Natural) return Float is
           ((Float (Pixel) + 0.5) * Float (Asset.Grid) / Float (Draw_Size));

         --  Whether (PX, PY), on the grid, is in a triangle: on one side of
         --  its three edges.
         function Within (Tri : Icon_Asset_Tri; PX, PY : Float) return Boolean is
            function Side (X1, Y1, X2, Y2 : Natural) return Float is
              ((PX - Float (X1)) * (Float (Y2) - Float (Y1)) - (PY - Float (Y1)) * (Float (X2) - Float (X1)));
            A : constant Float := Side (Tri.X1, Tri.Y1, Tri.X2, Tri.Y2);
            B : constant Float := Side (Tri.X2, Tri.Y2, Tri.X3, Tri.Y3);
            C : constant Float := Side (Tri.X3, Tri.Y3, Tri.X1, Tri.Y1);
         begin
            return
              (A >= 0.0 and then B >= 0.0 and then C >= 0.0)
              or else (A <= 0.0 and then B <= 0.0 and then C <= 0.0);
         end Within;

         function Filled (Column, Row : Natural) return Boolean is
            PX : constant Float := Grid (Column);
            PY : constant Float := Grid (Row);
         begin
            return
              (for some Rect of Asset.Rectangles =>
                 PX >= Float (Rect.Grid_X) and then PX < Float (Rect.Grid_X + Rect.Grid_W)
                 and then PY >= Float (Rect.Grid_Y) and then PY < Float (Rect.Grid_Y + Rect.Grid_H))
              or else (for some Tri of Asset.Triangles => Within (Tri, PX, PY));
         end Filled;

         Run : Natural;
      begin
         for Row in 0 .. Draw_Size - 1 loop
            Run := 0;
            --  One column past the last, where a run reaching the edge ends.
            for Column in 0 .. Draw_Size loop
               if Column < Draw_Size and then Filled (Column, Row) then
                  Run := Run + 1;
               elsif Run > 0 then
                  Add_Overlay_Rect (X + Column - Run, Y + Row, Run, 1, Color);
                  Run := 0;
               end if;
            end loop;
         end loop;
      end Fill_In_Overlay;
   begin
      if Draw_Size = 0 then
         return;
      end if;

      --  Drawn just below as triangles and rectangles: the command only
      --  records where the icon is, so the backend does not draw it again.
      Result.Icons.Append
        ((Asset_Icon_Command (Icon_Name, X, Y, Draw_Size, Overlay => Overlay) with delta Class => Placed_Icon));

      --  Drawn here at sub-pixel precision, so the edges of a small glyph
      --  read as smoothly as the favourite star beside it.
      if Asset.Valid and then Overlay then
         Fill_In_Overlay;
      elsif Asset.Valid then
         Add_Asset_Shapes (Asset, X, Y, Draw_Size, Precise => True, Color_Of => Glyph_Color'Access);
      end if;
   end Add_Toolbar_Asset_Icon;
