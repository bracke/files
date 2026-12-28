separate (Files.Rendering.Build_Frame_Commands)
   procedure Begin_Overlay_Level is
      Icons : Natural := 0;
   begin
      for Icon of Result.Icons loop
         if Icon.Overlay then
            Icons := Icons + 1;
         end if;
      end loop;
      Result.Overlay_Levels.Append
        (Overlay_Level'(Rectangles => Natural (Result.Overlay_Rectangles.Length),
                        Icons      => Icons,
                        Glyphs     => Natural (Result.Overlay_Text.Length)));
   end Begin_Overlay_Level;
