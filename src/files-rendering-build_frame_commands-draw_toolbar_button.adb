separate (Files.Rendering.Build_Frame_Commands)
   procedure Draw_Toolbar_Button
     (Command      : Files.Commands.Registered_Command_Id;
      X, Y         : Natural;
      Button_W     : Natural;
      Button_H     : Natural;
      Group_Before : Boolean := False;
      Group_After  : Boolean := False;
      Enabled      : Boolean := True;
      On           : Boolean := False;
      Live         : Boolean := False;
      Overlay      : Boolean := False;
      Name_Key     : String := "")
   is
      Area    : constant Guikit.Layout.Toolbar_Button_Area :=
        Guikit.Layout.Toolbar_Button_Area_Of
          (X, Y, Button_W, Button_H, Line_Height, Group_Before => Group_Before, Group_After => Group_After);
      Hovered : constant Boolean :=
        (Has_Hover or else (Live and then Pointer.Has_Hover))
        and then Contains_Point (X, Y, Button_W, Button_H, Hover_X, Hover_Y);
      Pressed : constant Boolean := Is_Pressed (X, Y, Button_W, Button_H, Live);
   begin
      if Button_W = 0 or else Button_H = 0 then
         return;
      end if;
      if Overlay then
         Guikit.Widgets.Draw_Toolbar_Button
           (Result.Overlay_Rectangles, Layout.Width, Layout.Height, Area,
            Hovered => Hovered, Pressed => Pressed, On => On);
      else
         Guikit.Widgets.Draw_Toolbar_Button
           (Result.Rectangles, Layout.Width, Layout.Height, Area,
            Hovered => Hovered, Pressed => Pressed, On => On);
      end if;
      if Command = Files.Commands.Select_Drive_Command then
         Add_Toolbar_Drive_Icon (Area.Icon_X, Area.Icon_Y, Area.Icon_Size, Enabled);
      else
         Add_Toolbar_Asset_Icon (Command, Area.Icon_X, Area.Icon_Y, Area.Icon_Size, Enabled, Overlay);
      end if;
      if Name_Key = "" then
         Add_Command_Tooltip (X, Y, Button_W, Button_H, Command);
      else
         Add_Tooltip (X, Y, Button_W, Button_H, Name_Key);
      end if;
      Add_Accessibility_Node
        (Role_Button, X, Y, Button_W, Button_H,
         (if Name_Key = "" then Command_Label (Command) else Localized (Name_Key)),
         Localized (Files.Commands.Description_Key (Command)),
         Enabled  => Enabled,
         Selected => On);
   end Draw_Toolbar_Button;
