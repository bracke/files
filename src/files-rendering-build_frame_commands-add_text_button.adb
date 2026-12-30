separate (Files.Rendering.Build_Frame_Commands)
   procedure Add_Text_Button
     (X, Y, Width, Height : Natural;
      Label_Key           : String;
      On                  : Boolean := False;
      Enabled             : Boolean := True;
      Overlay             : Boolean := True;
      Caption             : String := "")
   is
      procedure Draw
        (Rectangles : in out Rectangle_Command_Vectors.Vector;
         Text       : in out Text_Command_Vectors.Vector) is
      begin
         Guikit.Widgets.Draw_Button
           (Rectangles, Text, Layout.Width, Layout.Height,
            X           => X,
            Y           => Y,
            Room_Width  => Width,
            Room_Height => Height,
            Label       => (if Caption = "" then Localized (Label_Key) else To_Unbounded_String (Caption)),
            Line_Height => Line_Height,
            Hovered     => Is_Hovered (X, Y, Width, Height),
            Pressed     => Is_Pressed (X, Y, Width, Height),
            On          => On,
            Enabled     => Enabled);
      end Draw;
   begin
      if Width = 0 or else Height = 0 then
         return;
      end if;
      if Overlay then
         Draw (Result.Overlay_Rectangles, Result.Overlay_Text);
      else
         Draw (Result.Rectangles, Result.Text);
      end if;
      Add_Accessibility_Node (Role_Button, X, Y, Width, Height, Localized (Label_Key), Selected => On,
         Enabled => Enabled);
   end Add_Text_Button;
