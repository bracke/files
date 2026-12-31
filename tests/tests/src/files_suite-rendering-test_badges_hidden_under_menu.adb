with Files.File_Types;
with Files.Preference_Types;
with Files.UI_Types;
separate (Files_Suite.Rendering)
   --  An extension badge's letters are composited after every overlay
   --  rectangle, so one under an open menu must not be drawn at all; nor a
   --  git mark, which ends as far down as its icon and says what it means.
   procedure Test_Badges_Hidden_Under_Menu (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Snap : View_Snapshot := Sample_Snapshot (12, Files.Preference_Types.Large_Icons);

      function Is_Mark (Icon : Guikit.Draw.Icon_Command) return Boolean is
        (Ada.Strings.Fixed.Index (To_String (Icon.Icon_Id), "gitmark:") = 1);

      function Mark_Count (Frame : Frame_Commands) return Natural is
         Count : Natural := 0;
      begin
         for Icon of Frame.Icons loop
            Count := Count + (if Is_Mark (Icon) then 1 else 0);
         end loop;
         return Count;
      end Mark_Count;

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
            Item.Git := Files.Types.Git_Mark'Val (1 + Index mod 5);
            Snap.Items.Replace_Element (Positive (Index), Item);
         end;
      end loop;

      declare
         Plain  : constant Frame_Commands := Build_Frame_Commands (Snap, 900, 600, 20);
         Layout : constant Guikit.Draw.Layout_Metrics := Calculate_Layout (Snap, 900, 600, 20);
      begin
         Assert (Badge_Count (Plain) = 12, "every file has its badge with no menu open:" & Badge_Count (Plain)'Image);
         Files_Suite.Support.Assert_Equal (Mark_Count (Plain), 12, "every file has its git mark");
         declare
            First : constant Item_Layout := Calculate_Item_Layout (Snap, Layout, 20).First_Element;
            Hover : constant Frame_Commands :=
              Build_Frame_Commands
                (Snap, 900, 600, 20,
                 Pointer => (Hover_X   => First.Icon_X + First.Icon_Size / 2,
                             Hover_Y   => First.Icon_Y + First.Icon_Size / 2,
                             Has_Hover => True,
                             others    => <>));
         begin
            Assert ((for some Tip of Hover.Tooltips =>
                       To_String (Tip.Text) = Files.Localization.Text ("git.mark.untracked")),
                    "the icon under the pointer says what its mark means");
            --  Marks stand in one place of their cells, whatever is drawn there.
            declare
               Folder : Item_Snapshot := Snap.Items.Element (1);
               Wide   : Item_Snapshot := Snap.Items.Element (1);

               function Mark_X (Item : Item_Snapshot) return Natural is
                  Changed : View_Snapshot := Snap;
               begin
                  Changed.Items.Replace_Element (1, Item);
                  for Icon of Build_Frame_Commands (Changed, 900, 600, 20).Icons loop
                     if Is_Mark (Icon) then
                        return Icon.X;
                     end if;
                  end loop;
                  return 0;
               end Mark_X;
            begin
               Folder.Kind := Files.Types.Directory_Item;
               Folder.Icon := Files.File_Types.Folder_Icon;
               Wide.Thumbnail_Available := True;
               Wide.Thumbnail_Path := To_Unbounded_String ("wide");
               Wide.Thumbnail_Width := 40;
               Wide.Thumbnail_Height := 10;
               Files_Suite.Support.Assert_Equal
                 (Mark_X (Folder), Mark_X (Snap.Items.Element (1)), "a folder's mark is where a document's is");
               Files_Suite.Support.Assert_Equal
                 (Mark_X (Wide), Mark_X (Snap.Items.Element (1)), "and so is a wide picture's");
            end;
            for Icon of Plain.Icons loop
               if Is_Mark (Icon) then
                  Assert (Icon.Draw_Width = Icon.Draw_Height and then Icon.Draw_Width > 20, "a mark is easily seen");
                  Assert (Icon.Y + Icon.Draw_Height in First.Icon_Y + First.Icon_Size + 1
                                                     .. First.Icon_Y + First.Icon_Size + 4,
                          "its disc ends where the icon does");
                  exit;
               end if;
            end loop;
         end;
         Snap.Context_Menu_Open := True;
         Snap.Context_Menu_Target := Files.UI_Types.Context_Menu_Item;
         Snap.Context_Menu_X := Layout.Main_X + 20;
         Snap.Context_Menu_Y := Layout.Main_Y + 20;
         declare
            Menu    : constant Frame_Commands := Build_Frame_Commands (Snap, 900, 600, 20);
            Panel_W : Natural := 0;
         begin
            Assert (Mark_Count (Menu) < 12, "nor the git marks:" & Mark_Count (Menu)'Image);
            Assert (Badge_Count (Menu) < 12, "the badges under the menu are not drawn:" & Badge_Count (Menu)'Image);
            for Rect of Menu.Overlay_Rectangles loop
               if Rect.Color = Guikit.Draw.Pane_Color then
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

      --  Whatever part of the last row is in view, its badges stay at their
      --  icons, and a menu opened over them is drawn. Flat pictures start
      --  lower than the icons beside them, so the cut takes some of a row.
      Snap := Sample_Snapshot (60, Files.Preference_Types.Large_Icons);
      for Index in 1 .. 60 loop
         declare
            Item : Item_Snapshot := Snap.Items.Element (Index);
         begin
            Item.Name := To_Unbounded_String ("item" & Index'Image & ".jpg");
            Item.Git := Files.Types.Git_Mark'Val (Index mod 6);
            if Index mod 3 = 0 then
               Item.Thumbnail_Available := True;
               Item.Thumbnail_Path := To_Unbounded_String ("flat");
               Item.Thumbnail_Width := 40;
               Item.Thumbnail_Height := 4;
            end if;
            Snap.Items.Replace_Element (Index, Item);
         end;
      end loop;
      for Height in 420 .. 640 loop
         Snap.Context_Menu_Open := False;
         declare
            Layout : constant Guikit.Draw.Layout_Metrics := Calculate_Layout (Snap, 900, Height, 20);
            Bottom : constant Natural := Layout.Main_Y + Layout.Main_Height;
            Plain  : constant Frame_Commands := Build_Frame_Commands (Snap, 900, Height, 20);
            Tops   : Files.Types.String_Sets.Set;
            Whole  : constant Item_Layout := Calculate_Item_Layout (Snap, Layout, 20).First_Element;
            Stride : constant Positive := Calculate_Main_View_Layout (Snap, Layout, 20).Row_Stride;
            Offset : Natural := 0;
         begin
            for Icon of Plain.Icons loop
               Assert (Icon.Y < Bottom, "nothing starts below the view, height" & Height'Image);
               if Ada.Strings.Fixed.Index (To_String (Icon.Icon_Id), "extlabel:") = 1 then
                  Offset := (if Offset = 0 then Icon.Y - Whole.Icon_Y else Offset);
                  Tops.Include (Natural'Image ((Icon.Y - Whole.Icon_Y - Offset) mod Stride));
               end if;
            end loop;
            Files_Suite.Support.Assert_Equal
              (Natural (Tops.Length), 1, "every row's badges are as far down its icons, height" & Height'Image);
            Snap.Context_Menu_Open := True;
            Snap.Context_Menu_Target := Files.UI_Types.Context_Menu_Item;
            Snap.Context_Menu_X := Layout.Main_X + 20;
            Snap.Context_Menu_Y := Layout.Main_Y + 20;
            declare
               Menu : constant Frame_Commands := Build_Frame_Commands (Snap, 900, Height, 20);

               function Pictures (Frame : Frame_Commands) return Natural is
                  Count : Natural := 0;
               begin
                  for Icon of Frame.Icons loop
                     Count := Count
                       + (if To_String (Icon.Icon_Id) = Files.File_Types.Thumbnail_Icon_Name then 1 else 0);
                  end loop;
                  return Count;
               end Pictures;
            begin
               Files_Suite.Support.Assert_Equal
                 (Pictures (Menu), Pictures (Plain), "a menu takes no picture away, height" & Height'Image);
               Assert (Badge_Count (Menu) < Badge_Count (Plain), "only badges under it, height" & Height'Image);
            end;
         end;
      end loop;
   end Test_Badges_Hidden_Under_Menu;
