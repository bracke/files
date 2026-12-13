with Interfaces;

with Glfw.Windows.Icon;

with Files.Images;
with Files.Resources;

package body Files.Application.Window_Icon is

   --  A size window managers scale down cleanly to a title bar or switcher.
   Side : constant := 48;

   procedure Set (Window : not null access Glfw.Windows.Window) is
      Path  : constant String := Files.Resources.Share_Path ("icons/hicolor/scalable/apps/files.svg");
      Drawn : Files.Images.Decoded_Image;
   begin
      if Path = "" then
         return;
      end if;
      Drawn := Files.Images.Decode_Image_To_Pixels (Path, Side);
      if not Drawn.Available or else Drawn.Width = 0 or else Drawn.Height = 0
        or else Natural (Drawn.Pixels.Length) /= Drawn.Width * Drawn.Height * 4
      then
         return;
      end if;
      declare
         Pixels : Glfw.Windows.Icon.RGBA_Pixels (1 .. Drawn.Width * Drawn.Height * 4);
         Next   : Positive := Pixels'First;
      begin
         for Value of Drawn.Pixels loop
            Pixels (Next) := Interfaces.Unsigned_8 (Value);
            Next := Next + 1;
         end loop;
         Glfw.Windows.Icon.Set_Icon (Window, Pixels, Drawn.Width, Drawn.Height);
      end;
   end Set;

end Files.Application.Window_Icon;
