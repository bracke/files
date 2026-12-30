separate (Files.File_System.Embedded_Pictures)
function Music_Cover (Path : String; Max_Size : Natural) return Files.Images.Decoded_Image is
   use type Audiolib.Status_Code;

   File   : Audiolib.Sources.File_Source;
   Status : Audiolib.Status_Code;
   Result : Files.Images.Decoded_Image;

   --  The first picture that decodes is the one shown.
   procedure Receive (Data : Audiolib.Byte_Array; Accepted : out Boolean) is
   begin
      Result := Files.Images.Decode_Image_Data (Data, Max_Size);
      Accepted := Result.Available;
   end Receive;
begin
   File.Open (Path, Status);
   if Status = Audiolib.Ok then
      Audiolib.Pictures.Embedded (File, Receive'Access);
      File.Close;
   end if;
   return Result;
exception
   when others =>
      if File.Is_Open then
         File.Close;
      end if;
      raise;
end Music_Cover;
