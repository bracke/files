separate (Files.Rendering.Build_Frame_Commands)
   procedure Append_Text
     (Target : in out Text_Command_Vectors.Vector;
      X      : Natural;
      Y      : Natural;
      Text_W : Natural;
      Text_H : Natural;
      Text   : UString;
      Color  : Render_Color;
      Fit    : Boolean;
      Scale_To_Box : Boolean;
      Italic : Boolean;
      Mirror_Glyph : Boolean := False;
      Cut_Columns  : Natural := Guikit.Draw.Auto_Cut)
   is
      Draw_W   : constant Natural := Clipped_Size (X, Text_W, Layout.Width);
      Draw_H   : constant Natural := Clipped_Size (Y, Text_H, Layout.Height);
      Cell_W   : constant Positive := Guikit.Layout.Caret_Advance_Width (Line_Height);
      Capacity : constant Natural := Draw_W / Cell_W;
      Fitted   : constant UString := (if Fit then Fitted_Text_For (Text, Capacity) else Text);
      Was_Truncated : constant Boolean := Fit and then Fitted /= Text;
   begin
      if Draw_W > 0 and then Draw_H > 0 and then Length (Fitted) > 0 then
         Target.Append
           (Text_Command'
              (X            => X,
               Y            => Y,
               Width        => Draw_W,
               Height       => Draw_H,
               Text         => Fitted,
               Color        => Color,
               Truncated    => Was_Truncated,
               Scale_To_Box => Scale_To_Box,
               Align_End    => False,
               Italic       => Italic,
               Mirror_Glyph => Mirror_Glyph,
               Cut_Columns  => Cut_Columns,
               Clip_Bottom  => 0,
               Zoomed       => False));
      end if;
   end Append_Text;
