separate (Files.File_System.Embedded_Pictures)
procedure Turn (Image : in out Files.Images.Decoded_Image; Orientation : Natural) is
   Width  : constant Natural := Image.Width;
   Height : constant Natural := Image.Height;
   Result : Files.Images.Decoded_Image := Image;
   To_X, To_Y : Natural;
begin
   if Orientation not in 3 | 6 | 8 then
      return;
   elsif Orientation /= 3 then
      Result.Width := Height;
      Result.Height := Width;
      Result.Source_Width := Image.Source_Height;
      Result.Source_Height := Image.Source_Width;
   end if;
   for Y in 0 .. Height - 1 loop
      for X in 0 .. Width - 1 loop
         case Orientation is
            when 3 =>
               To_X := Width - 1 - X;
               To_Y := Height - 1 - Y;
            when 6 =>
               To_X := Height - 1 - Y;
               To_Y := X;
            when others =>
               To_X := Y;
               To_Y := Width - 1 - X;
         end case;
         for Channel in 0 .. 3 loop
            Result.Pixels.Replace_Element
              (Result.Pixels.First_Index + (To_Y * Result.Width + To_X) * 4 + Channel,
               Image.Pixels.Element (Image.Pixels.First_Index + (Y * Width + X) * 4 + Channel));
         end loop;
      end loop;
   end loop;
   Image := Result;
end Turn;
