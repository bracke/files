separate (Files.Rendering.Build_Frame_Commands)
   procedure Hide_Covered_Badges is
      function Covers (Panel : Guikit.Draw.Rectangle_Command; Icon : Icon_Command) return Boolean is
        (Panel.Color not in Marquee_Color | Modal_Backdrop_Color | Shadow_Color
         and then Icon.X < Panel.X + Panel.Width
         and then Panel.X < Icon.X + Icon.Draw_Width
         and then Icon.Y < Panel.Y + Panel.Height
         and then Panel.Y < Icon.Y + Icon.Draw_Height);
      Panels : Guikit.Draw.Rectangle_Command_Vectors.Vector;
   begin
      if Badges.Is_Empty or else Panels_From > Natural (Result.Overlay_Rectangles.Length) then
         return;
      end if;
      for Index in Panels_From .. Positive (Result.Overlay_Rectangles.Length) loop
         Panels.Append (Result.Overlay_Rectangles.Element (Index));
      end loop;
      --  Last first: taking one out moves only those after it.
      for Badge of reverse Badges loop
         if (for some Panel of Panels => Covers (Panel, Result.Icons.Element (Badge.Icon))) then
            Result.Icons.Delete (Badge.Icon);
            if Badge.Rect > 0 then
               Result.Overlay_Rectangles.Delete (Badge.Rect);
            end if;
            --  Badges are the views', under every level begun since.
            for Level of Result.Overlay_Levels loop
               Level.Rectangles := Level.Rectangles - (if Badge.Rect > 0 then 1 else 0);
               Level.Icons := Level.Icons - 1;
            end loop;
         end if;
      end loop;
   end Hide_Covered_Badges;
