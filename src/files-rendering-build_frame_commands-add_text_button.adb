separate (Files.Rendering.Build_Frame_Commands)
   procedure Add_Text_Button
     (X, Y, Width, Height : Natural;
      Label_Key           : String;
      On                  : Boolean := False;
      Enabled             : Boolean := True) is
   begin
      if Width = 0 or else Height = 0 then
         return;
      end if;
      Guikit.Widgets.Draw_Button
        (Result.Overlay_Rectangles, Result.Overlay_Text, Layout.Width, Layout.Height,
         X           => X,
         Y           => Y,
         Room_Width  => Width,
         Room_Height => Height,
         Label       => Localized (Label_Key),
         Line_Height => Line_Height,
         Hovered     => Is_Hovered (X, Y, Width, Height),
         Pressed     => Is_Pressed (X, Y, Width, Height),
         On          => On,
         Enabled     => Enabled);
      Add_Accessibility_Node (Role_Button, X, Y, Width, Height, Localized (Label_Key), Selected => On,
         Enabled => Enabled);
   end Add_Text_Button;
