with Ada.Containers;
with Files.File_Types;
with Files.Preference_Types;
separate (Files_Suite.Rendering)
   --  A large icon's badge names the extension whole when it fits the icon,
   --  not only its first three characters.
   procedure Test_Badges_Show_Whole_Extensions (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Snap  : View_Snapshot := Sample_Snapshot (3, Files.Preference_Types.Large_Icons);
      Names : constant array (1 .. 3) of Ada.Strings.Unbounded.Unbounded_String :=
        [To_Unbounded_String ("data.json"),
         To_Unbounded_String ("notes.txt"),
         To_Unbounded_String ("thing.averyveryverylongextension")];
      Long  : constant String := "averyveryverylongextension";
      Json, Txt, Cut : Boolean := False;
   begin
      for Index in Names'Range loop
         declare
            Item : Item_Snapshot := Snap.Items.Element (Index);
         begin
            Item.Name := Names (Index);
            Snap.Items.Replace_Element (Index, Item);
         end;
      end loop;
      for Icon of Build_Frame_Commands (Snap, 900, 600, 20).Icons loop
         declare
            Id : constant String := To_String (Icon.Icon_Id);
         begin
            if Ada.Strings.Fixed.Index (Id, "extlabel:") = 1 then
               declare
                  Shown : constant String := Id (Id'First + 9 .. Id'Last);
               begin
                  Json := Json or else Shown = "json";
                  Txt := Txt or else Shown = "txt";
                  if Shown'Length <= Long'Length and then Shown = Long (Long'First .. Long'First + Shown'Length - 1)
                  then
                     Cut := True;
                     Assert (Shown'Length in 3 .. 8, "a long extension is cut to three to eight characters: " & Shown);
                  end if;
               end;
            end if;
         end;
      end loop;
      --  The tabs of a row end as far down as each other, a flat picture's too.
      declare
         Flat   : Item_Snapshot := Snap.Items.Element (2);
         Bottom : Natural := 0;
         Tabs   : Natural := 0;
      begin
         Flat.Name := To_Unbounded_String ("flat.png");
         Flat.Thumbnail_Available := True;
         Flat.Thumbnail_Path := To_Unbounded_String ("flat");
         Flat.Thumbnail_Width := 40;
         Flat.Thumbnail_Height := 10;
         Snap.Items.Replace_Element (2, Flat);
         for Tab of Build_Frame_Commands (Snap, 900, 600, 20).Overlay_Rectangles loop
            if Tab.Color = Canvas_Color then
               Tabs := Tabs + 1;
               if Tabs = 1 then
                  Bottom := Tab.Y + Tab.Height;
               end if;
               Files_Suite.Support.Assert_Equal (Tab.Y + Tab.Height, Bottom, "a tab ends as far down as the others");
            end if;
         end loop;
         Files_Suite.Support.Assert_Equal (Tabs, 3, "every file has its tab");
         --  A picture as high as an icon ends, its line included, where the tabs do.
         Flat.Thumbnail_Width := 30;
         Flat.Thumbnail_Height := 40;
         Snap.Items.Replace_Element (2, Flat);
         declare
            Frame  : constant Frame_Commands := Build_Frame_Commands (Snap, 900, 600, 20);
            Lowest : Natural := 0;
         begin
            for Icon of Frame.Icons loop
               if To_String (Icon.Icon_Id) = "thumbnail" then
                  for Side of Frame.Rectangles loop
                     if Side.Color = Border_Color and then Side.X = Icon.X - 1 and then Side.Width = Icon.Draw_Width + 2
                     then
                        Lowest := Natural'Max (Lowest, Side.Y + Side.Height);
                     end if;
                  end loop;
               end if;
            end loop;
            Files_Suite.Support.Assert_Equal (Lowest, Bottom, "a picture's line ends where its tab does");
         end;
         Flat.Name := Names (2);
         Flat.Thumbnail_Available := False;
         Snap.Items.Replace_Element (2, Flat);
      end;
      --  An empty folder is drawn with its own picture: the frame differs
      --  from the one with a plain folder in its place.
      declare
         Folder : Item_Snapshot := Snap.Items.Element (1);
         Plain, Empty : Frame_Commands;
         use type Ada.Containers.Count_Type;
      begin
         Folder.Name := To_Unbounded_String ("folder");
         Folder.Kind := Files.Types.Directory_Item;
         Folder.Icon := Files.File_Types.Folder_Icon;
         Snap.Items.Replace_Element (1, Folder);
         Plain := Build_Frame_Commands (Snap, 900, 600, 20);
         Folder.Icon := Files.File_Types.Empty_Folder_Icon;
         Snap.Items.Replace_Element (1, Folder);
         Empty := Build_Frame_Commands (Snap, 900, 600, 20);
         Assert (Plain.Rectangles.Length /= Empty.Rectangles.Length,
                 "an empty folder is drawn differently from a folder:"
                 & Plain.Rectangles.Length'Image & Empty.Rectangles.Length'Image);
      end;
      Assert (Json, "a four-letter extension is shown whole");
      Assert (Txt, "a three-letter extension is shown as before");
      Assert (Cut, "a very long extension still has a badge");
   end Test_Badges_Show_Whole_Extensions;
