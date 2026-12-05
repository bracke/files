separate (Files.Rendering.Build_Frame_Commands.Draw_Main_View)
   --  The dragged item's preview, an icon and name beside the pointer.
   --  Its row is looked up, not searched for: this draws on every pointer
   --  move of a drag.
   procedure Draw_Drag_Preview is
      Row : constant Natural := Files.Rendering.Layouts.Row_Position_Of (Snapshot, Drag_Item_Index);
   begin
      if Row in 1 .. Natural (Snapshot.Items.Length) then
         declare
            Item : Item_Snapshot renames Snapshot.Items (Positive (Row));
         begin
            if Item.Visible_Index = Drag_Item_Index then
               declare
                  Place : constant Files.Rendering.Geometry.Drag_Preview_Placement :=
                    Files.Rendering.Geometry.Calculate_Drag_Preview_Placement
                      (Width, Height, Hover_X, Hover_Y, Line_Height);
               begin
                  Add_Overlay_Rect (Place.Panel_X, Place.Panel_Y, Place.Panel_W, Place.Panel_H, Hover_Color);
                  Add_Overlay_Border (Place.Panel_X, Place.Panel_Y, Place.Panel_W, Place.Panel_H, Selection_Color);
                  Add_Icon (Item, Place.Icon_X, Place.Icon_Y, Place.Icon_Size, Overlay => True);
                  Add_Overlay_Text
                    (Place.Text_X, Place.Text_Y, Place.Text_W, Place.Text_H, Item.Name, Fit => True);
               end;
            end if;
         end;
      end if;
   end Draw_Drag_Preview;
