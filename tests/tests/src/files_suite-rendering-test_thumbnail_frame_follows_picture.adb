with Ada.Containers;
with Files.Preference_Types;
with Guikit.Draw;
with Guikit.Shared_Bytes;
separate (Files_Suite.Rendering)
   procedure Test_Thumbnail_Frame_Follows_Picture (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);

      --  A wide picture (4:3, as a photo is), a tall one and a square one.
      type Shape is record
         Width, Height : Positive;
      end record;
      Shapes : constant array (1 .. 3) of Shape := [(96, 72), (54, 96), (96, 96)];
   begin
      for Picture of Shapes loop
         declare
            Snapshot : View_Snapshot := Sample_Snapshot (1, Files.Preference_Types.Large_Icons);
            Item     : Item_Snapshot := Snapshot.Items.Element (1);
            Pixels   : Guikit.Draw.Byte_Vectors.Vector;
            Frame    : Frame_Commands;
            Found    : Boolean := False;
            Label    : constant String := Picture.Width'Image & " x" & Picture.Height'Image;
         begin
            Pixels.Append (255, Ada.Containers.Count_Type (Picture.Width * Picture.Height * 4));
            Item.Thumbnail_Available := True;
            Item.Thumbnail_Path := To_Unbounded_String ("/thumbnails/one.png");
            Item.Thumbnail_Width := Picture.Width;
            Item.Thumbnail_Height := Picture.Height;
            Item.Thumbnail.Pixels := Guikit.Shared_Bytes.To_Shared (Pixels);
            Snapshot.Items.Replace_Element (1, Item);
            Frame := Build_Frame_Commands (Snapshot, Width => 1200, Height => 800, Line_Height => 20);
            for Icon of Frame.Icons loop
               if Icon.Thumbnail_Width = Picture.Width then
                  Found := True;
                  declare
                     --  Where the picture is drawn: the tile's box, or all of
                     --  the icon's square for a square picture.
                     Drawn_W : constant Natural := (if Icon.Draw_Width > 0 then Icon.Draw_Width else Icon.Size);
                     Drawn_H : constant Natural := (if Icon.Draw_Height > 0 then Icon.Draw_Height else Icon.Size);
                     Top, Left, Outside : Boolean := False;
                  begin
                     Assert (abs (Drawn_W * Picture.Height - Drawn_H * Picture.Width) <= 2 * Picture.Width,
                             "the picture keeps its proportions:" & Label & " drawn" & Drawn_W'Image
                             & Drawn_H'Image & " in" & Icon.Size'Image);
                     for Rect of Frame.Rectangles loop
                        --  The frame's top and left lines, one pixel outside
                        --  the picture.
                        if Rect.X = Icon.X - 1 and then Rect.Y = Icon.Y - 1 then
                           Top := Top or else (Rect.Width = Drawn_W + 2 and then Rect.Height = 1);
                           Left := Left or else (Rect.Height = Drawn_H + 2 and then Rect.Width = 1);
                        end if;
                        --  Nothing else of an icon shows past the picture:
                        --  the square frame did, above and below a wide one.
                        if Rect.Width > 1 and then Rect.Height > 1
                          and then Rect.Width <= Icon.Size and then Rect.Height <= Icon.Size
                          and then Rect.X + Rect.Width > Icon.X and then Rect.X < Icon.X + Drawn_W
                          and then Rect.Y + Rect.Height > Icon.Y and then Rect.Y < Icon.Y + Drawn_H
                          and then (Rect.Y < Icon.Y - 1 or else Rect.Y + Rect.Height > Icon.Y + Drawn_H + 1
                                    or else Rect.X < Icon.X - 1 or else Rect.X + Rect.Width > Icon.X + Drawn_W + 1)
                        then
                           Outside := True;
                        end if;
                     end loop;
                     Assert (Top and then Left, "a line frames the picture where it is drawn:" & Label);
                     Assert (not Outside, "no icon shape reaches past the picture:" & Label);
                  end;
               end if;
            end loop;
            Assert (Found, "the thumbnail is drawn:" & Label);
         end;
      end loop;
   end Test_Thumbnail_Frame_Follows_Picture;
