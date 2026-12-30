separate (Files.File_System.Embedded_Pictures)
procedure Fit (Image : in out Files.Images.Decoded_Image; Max_Size : Natural) is
   Longest : constant Natural := Natural'Max (Image.Width, Image.Height);

   procedure Fill (Target : out Guikit.Shared_Bytes.Byte_Buffer) is
   begin
      for Index in 0 .. Target'Length - 1 loop
         Target (Target'First + Index) := Image.Pixels.Element (Image.Pixels.First_Index + Index);
      end loop;
   end Fill;
begin
   if not Image.Available or else Max_Size = 0 or else Longest <= Max_Size then
      return;
   end if;
   declare
      Width  : constant Positive := Positive'Max (1, Image.Width * Max_Size / Longest);
      Height : constant Positive := Positive'Max (1, Image.Height * Max_Size / Longest);
      Scaled : constant Guikit.Shared_Bytes.Bytes :=
        Guikit.Picture_Scaling.Scaled
          (Guikit.Shared_Bytes.Create (Image.Width * Image.Height * 4, Fill'Access),
           Image.Width, Image.Height, Width, Height);
   begin
      Image.Pixels.Set_Length (Ada.Containers.Count_Type (Width * Height * 4));
      for Index in 0 .. Width * Height * 4 - 1 loop
         Image.Pixels.Replace_Element (Image.Pixels.First_Index + Index, Scaled.Element (Index + 1));
      end loop;
      Image.Width := Width;
      Image.Height := Height;
   end;
end Fit;
