with Files.Preference_Types;
with Ada.Containers;
with Files.File_Types;
with Guikit.Shared_Bytes;
separate (Files_Suite.Rendering)
   procedure Test_Quick_Look_Image_High_Res (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Width  : constant Natural  := 1000;
      Height : constant Natural  := 800;
      LH     : constant Positive := 20;
      IW     : constant Natural  := 200;
      IH     : constant Natural  := 150;
      Snap   : View_Snapshot := Sample_Snapshot (3, Files.Preference_Types.Small_Icons);
      Frame  : Frame_Commands;
      Found  : Boolean := False;
   begin
      Snap.Quick_Look.Open := True;
      Snap.Quick_Look.Kind := Files.Quick_Look.Image_Content;
      Snap.Quick_Look.Name := To_Unbounded_String ("photo.png");
      Snap.Quick_Look.Icon := Files.File_Types.Image_Icon;
      Snap.Quick_Look.Image_Width := IW;
      Snap.Quick_Look.Image_Height := IH;
      Snap.Quick_Look.Image_Pixels :=
        Guikit.Shared_Bytes.To_Shared (Files.Types.Byte_Vectors.To_Vector (0, Ada.Containers.Count_Type (IW * IH * 4)));

      Frame := Build_Frame_Commands (Snap, Width, Height, LH);
      for Icon of Frame.Icons loop
         if Icon.Overlay and then Icon.Thumbnail_Width = IW and then Icon.Thumbnail_Height = IH then
            Found := True;
            Assert (Icon.Draw_Width > 0 and then Icon.Draw_Height > 0,
                    "the image preview draws at an explicit size");
            Assert (Icon.Draw_Width /= Icon.Draw_Height,
                    "the image preview draws non-square, preserving the 4:3 aspect");
         end if;
      end loop;
      Assert (Found,
              "the quick look image preview uses the full-resolution image, not the 64px thumbnail");
      Assert (not (for some Icon of Frame.Icons => Icon.Smooth), "the preview's own pixels are shown as they are");
      Snap.Quick_Look.Image_Stands_In := True;
      Frame := Build_Frame_Commands (Snap, Width, Height, LH);
      Assert ((for some Icon of Frame.Icons => Icon.Smooth and then Icon.Thumbnail_Width = IW),
              "a thumbnail standing in for it is enlarged smoothly");
   end Test_Quick_Look_Image_High_Res;
