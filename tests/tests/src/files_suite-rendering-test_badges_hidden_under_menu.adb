with Files.Preference_Types;
with Files.UI_Types;
separate (Files_Suite.Rendering)
   --  An extension badge's letters are composited after every overlay
   --  rectangle, so one under an open menu must not be drawn at all.
   procedure Test_Badges_Hidden_Under_Menu (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Snap : View_Snapshot := Sample_Snapshot (12, Files.Preference_Types.Large_Icons);

      function Badge_Count (Frame : Frame_Commands) return Natural is
         Count : Natural := 0;
      begin
         for Icon of Frame.Icons loop
            if Ada.Strings.Fixed.Index (To_String (Icon.Icon_Id), "extlabel:") = 1 then
               Count := Count + 1;
            end if;
         end loop;
         return Count;
      end Badge_Count;
   begin
      for Index in 1 .. Natural (Snap.Items.Length) loop
         declare
            Item : Item_Snapshot := Snap.Items.Element (Positive (Index));
         begin
            Item.Name := To_Unbounded_String ("item" & Integer'Image (Index) & ".txt");
            Snap.Items.Replace_Element (Positive (Index), Item);
         end;
      end loop;

      declare
         Plain  : constant Frame_Commands := Build_Frame_Commands (Snap, 900, 600, 20);
         Layout : constant Guikit.Draw.Layout_Metrics := Calculate_Layout (Snap, 900, 600, 20);
      begin
         Assert (Badge_Count (Plain) = 12, "every file has its badge with no menu open:" & Badge_Count (Plain)'Image);
         Snap.Context_Menu_Open := True;
         Snap.Context_Menu_Target := Files.UI_Types.Context_Menu_Item;
         Snap.Context_Menu_X := Layout.Main_X + 20;
         Snap.Context_Menu_Y := Layout.Main_Y + 20;
         declare
            Menu    : constant Frame_Commands := Build_Frame_Commands (Snap, 900, 600, 20);
            Panel_W : Natural := 0;
         begin
            Assert (Badge_Count (Menu) < 12, "the badges under the menu are not drawn:" & Badge_Count (Menu)'Image);
            for Rect of Menu.Overlay_Rectangles loop
               if Rect.Color = Guikit.Draw.Overlay_Color then
                  Panel_W := Natural'Max (Panel_W, Rect.Width);
                  for Icon of Menu.Icons loop
                     Assert
                       (Ada.Strings.Fixed.Index (To_String (Icon.Icon_Id), "extlabel:") /= 1
                        or else Icon.X >= Rect.X + Rect.Width
                        or else Rect.X >= Icon.X + Icon.Draw_Width
                        or else Icon.Y >= Rect.Y + Rect.Height
                        or else Rect.Y >= Icon.Y + Icon.Draw_Height,
                        "no badge is drawn over the menu's panel");
                  end loop;
               end if;
            end loop;
            Assert (Panel_W > 0, "the menu's panel was drawn");
         end;
      end;
   end Test_Badges_Hidden_Under_Menu;
