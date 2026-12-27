separate (Files.Rendering.Build_Frame_Commands)
   procedure Draw_Close_Button
     (Btn     : Close_Button_Layout;
      Overlay : Boolean)
   is
   begin
      if not Btn.Visible then
         return;
      end if;

      declare
         Hovered    : constant Boolean :=
           Is_Hovered (Btn.X, Btn.Y, Btn.Width, Btn.Height);
         Pressed    : constant Boolean := Is_Pressed (Btn.X, Btn.Y, Btn.Width, Btn.Height);

         --  The button into one layer's rectangles and text.
         procedure Draw_Into
           (Rectangles : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
            Text       : in out Guikit.Draw.Text_Command_Vectors.Vector) is
         begin
            Guikit.Widgets.Draw_Close_Button
              (Rectangles    => Rectangles,
               Text          => Text,
               Clip_Width    => Layout.Width,
               Clip_Height   => Layout.Height,
               Button_X      => Btn.X,
               Button_Y      => Btn.Y,
               Button_Width  => Btn.Width,
               Button_Height => Btn.Height,
               Line_Height   => Line_Height,
               Hovered       => Hovered,
               Pressed       => Pressed);
         end Draw_Into;
      begin
         if Overlay then
            Draw_Into (Result.Overlay_Rectangles, Result.Overlay_Text);
         else
            Draw_Into (Result.Rectangles, Result.Text);
         end if;

         Add_Accessibility_Node
           (Role_Button,
            Btn.X,
            Btn.Y,
            Btn.Width,
            Btn.Height,
            Localized ("command.action.close"));
      end;
   end Draw_Close_Button;
