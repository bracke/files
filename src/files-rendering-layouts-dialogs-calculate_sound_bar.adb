separate (Files.Rendering.Layouts.Dialogs)
   function Calculate_Sound_Bar
     (X, Y, Width, Height : Natural; Line_Height : Positive; Switch : Files.Sound_Types.Sound_Switch)
      return Sound_Bar_Layout
   is
      Button_W : constant Natural := Guikit.Layout.Calculate_Toolbar_Layout (Width, Line_Height).Button_Width;
      Box_Y    : constant Natural := Guikit.Layout.Saturating_Add (Y, Guikit.Layout.Toolbar_Input_Y (Line_Height));
      Box_H    : constant Natural := Guikit.Layout.Toolbar_Input_Height (Line_Height);
      Pad      : constant Natural := Guikit.Layout.Scaled (8, Line_Height);
      --  Room for "1:23:45".
      Time_W   : constant Natural :=
        Guikit.Layout.Saturating_Multiply (Guikit.Layout.Caret_Advance_Width (Line_Height), 7);
      --  Under this the position's slider is no use, and the volume, then the
      --  times, give way to it.
      Least_W  : constant Natural := Guikit.Layout.Scaled (80, Line_Height);
      Volume_W : constant Natural := Guikit.Layout.Scaled (100, Line_Height);
      Icon_W   : constant Natural := Line_Height;
      Left     : Natural := 0;
      Right    : Natural := (if Width > Pad then Width - Pad else 0);
      Result   : Sound_Bar_Layout;

      --  Whether Wanted fits beside the button and the slider.
      function Fits (Wanted : Natural) return Boolean is
        (Right > Left
         and then Right - Left >= Guikit.Layout.Saturating_Add (Least_W, Wanted));

      --  Another button, where it fits.
      procedure Add_Button (Box : out Preview_Button_Box) is
      begin
         Box := (others => <>);
         if Fits (Guikit.Layout.Saturating_Add (Button_W, Pad)) then
            Box := (X + Left, Box_Y, Button_W, Box_H);
            Left := Left + Button_W;
         end if;
      end Add_Button;
   begin
      Result.Box := (X, Y, Width, Height);
      if Width < Button_W or else Height < Box_H then
         return Result;
      end if;
      Result.Play := (X, Box_Y, Button_W, Box_H);
      Left := Button_W;
      --  A song's two more go before its own switch does.
      if Switch not in Files.Sound_Types.No_Switch then
         Add_Button (Result.Switch);
      end if;
      if Switch in Files.Sound_Types.Play_On_Switch then
         Add_Button (Result.Repeat);
         Add_Button (Result.Shuffle);
      end if;
      Left := Guikit.Layout.Saturating_Add (Left, Pad);
      if Fits (Guikit.Layout.Saturating_Multiply (Guikit.Layout.Saturating_Add (Time_W, Pad), 2)) then
         Result.Elapsed := (X + Left, Box_Y, Time_W, Box_H);
         Left := Left + Time_W + Pad;
         if Fits (Time_W + Volume_W + Icon_W + 3 * Pad) then
            Result.Volume := (X + Right - Volume_W, Box_Y, Volume_W, Box_H);
            Right := Right - Volume_W - Icon_W;
            Result.Volume_Icon := (X + Right, Y + Centered (Height, Icon_W), Icon_W, Icon_W);
            Right := Right - 2 * Pad;
         end if;
         Right := Right - Time_W;
         Result.Total := (X + Right, Box_Y, Time_W, Box_H);
         Right := Right - Pad;
      end if;
      if Right > Left then
         Result.Position := (X + Left, Box_Y, Right - Left, Box_H);
      end if;
      return Result;
   end Calculate_Sound_Bar;
