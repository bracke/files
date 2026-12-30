separate (Files.Application.Windows)
   procedure Append_Modal_Backdrop
     (Frame  : in out Files.Rendering.Frame_Commands;
      Width  : Natural;
      Height : Natural;
      Keep   : Boolean)
   is
      Main_Icons : Guikit.Draw.Icon_Command_Vectors.Vector;
   begin
      for Command of Frame.Icons loop
         if not Command.Overlay then
            Main_Icons.Append (Command);
         end if;
      end loop;
      if Keep then
         Frame.Overlay_Levels.Append
           (Guikit.Draw.Overlay_Level'
              (Rectangles => Natural (Frame.Overlay_Rectangles.Length),
               Icons      => Natural (Frame.Icons.Length) - Natural (Main_Icons.Length),
               Glyphs     => Natural (Frame.Overlay_Text.Length)));
      else
         Frame.Icons := Main_Icons;
         Frame.Overlay_Rectangles.Clear;
         Frame.Overlay_Text.Clear;
         Frame.Overlay_Levels.Clear;
      end if;
      Frame.Tooltips.Clear;
      Frame.Accessibility.Clear;

      if Width > 0 and then Height > 0 then
         Frame.Overlay_Rectangles.Append (Files.Rendering.Modal_Backdrop (Width, Height));
      end if;
   end Append_Modal_Backdrop;
