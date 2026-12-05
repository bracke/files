separate (Files.Rendering.Build_Frame_Commands)
   procedure Draw_Overlay_List
     (Rows               : Overlay_List_Row_Vectors.Vector;
      Region_X, Region_Y : Natural;
      Region_W, Region_H : Natural;
      Row_Height         : Natural;
      Text_Padding       : Natural;
      Accent             : Render_Color;
      Leading_Icon_Width : Natural := 0;
      Decorate           : access procedure (Index : Positive) := null)
   is
      List_Rows    : Guikit.List_Panel.List_Panel_Row_Vectors.Vector;
      --  List_Panel emits its own list and row accessibility; the overlay
      --  keeps its richer per-row nodes (a description, focus) below, so its
      --  nodes go to a throwaway vector.
      Discard_A11y : Guikit.Draw.Accessibility_Node_Vectors.Vector;
      Config : constant Guikit.List_Panel.List_Panel_Configuration :=
        (Line_Height         => Line_Height,
         Text_Padding        => Text_Padding,
         Show_Alternate_Rows => False,
         others              => <>);
   begin
      for Row of Rows loop
         declare
            Hovered : constant Boolean := Is_Hovered (Row.X, Row.Y, Row.Row_W, Row.Row_H);
            Pressed : constant Boolean := Is_Pressed (Row.X, Row.Y, Row.Row_W, Row.Row_H);
         begin
            List_Rows.Append
              (Guikit.List_Panel.List_Panel_Row'
                 (Label            => Row.Label,
                  Selected         => Row.Selected,
                  Enabled          => Row.Enabled,
                  Label_Color      => (if Row.Enabled then Text_Color else Disabled_Text_Color),
                  Accent_Color     => Accent,
                  Has_Background   => not Row.Selected,
                  Background_Color =>
                    (if Pressed and then Row.Enabled then Pressed_Color
                     elsif (Hovered and then Row.Enabled) or else Row.Highlighted then Hover_Color
                     else Overlay_Color),
                  others           => <>));
         end;
      end loop;

      Guikit.List_Panel.Draw_Frame
        (Rectangles         => Result.Overlay_Rectangles,
         Text               => Result.Overlay_Text,
         Accessibility      => Discard_A11y,
         Clip_Width         => Width,
         Clip_Height        => Height,
         Region_X           => Region_X,
         Region_Y           => Region_Y,
         Region_Width       => Region_W,
         Region_Height      => Region_H,
         Config             => Config,
         Rows               => List_Rows,
         Draw_Chrome        => False,
         Row_Height         => Row_Height,
         Leading_Icon_Width => Leading_Icon_Width);

      for Index in Rows.First_Index .. Rows.Last_Index loop
         declare
            Row : Overlay_List_Row renames Rows.Constant_Reference (Index);
         begin
            if Index > Rows.First_Index then
               Add_Overlay_Rect (Region_X, Row.Y, Region_W, 1, Border_Color);
            end if;
            if Decorate /= null then
               Decorate (Index);
            end if;
            Add_Accessibility_Node
              (Role_List_Item, Row.X, Row.Y, Row.Row_W, Row.Row_H, Row.Label, Row.Description,
               Enabled  => Row.Enabled,
               Selected => Row.Selected,
               Focused  => Row.Focused);
         end;
      end loop;
   end Draw_Overlay_List;
