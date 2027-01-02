with Ada.Streams.Stream_IO;
with Ada.Strings.Unbounded;
with Files.Diagnostics;
with Hostkit.Fs;

package body Files.File_System.Picture_Copying is

   use Ada.Strings.Unbounded;

   function Refused (Key : String) return Mutation_Result is
     ((Success => False, Error_Key => To_Unbounded_String (Key)));

   function Copy_Picture
     (Source : String;
      Target : String;
      Size   : Files.Prompts.Picture_Size;
      Format : Files.Images.Encoding.Picture_Format;
      Width  : out Natural;
      Height : out Natural)
      return Mutation_Result
   is
      use Ada.Streams;
      File    : Stream_IO.File_Type;
      Picture : constant Files.Images.Decoded_Image :=
        Files.Images.Decode_Image_To_Pixels (Source, Files.Images.Own_Size);
      Written : Boolean;
      New_Width, New_Height : Positive;
   begin
      Width := 0;
      Height := 0;
      if not Picture.Available or else Picture.Width = 0 or else Picture.Height = 0 then
         return Refused ("error.picture.unreadable");
      end if;
      Files.Prompts.Resized (Size, Picture.Width, Picture.Height, New_Width, New_Height);
      Hostkit.Fs.Create_Stream (File, Stream_IO.Out_File, Target);
      Written :=
        Files.Images.Encoding.Write
          (Stream_IO.Stream (File), Files.Images.Encoding.Scaled (Picture, New_Width, New_Height), Format);
      Stream_IO.Close (File);
      if not Written then
         return Refused ("error.picture.failed");
      end if;
      Width := New_Width;
      Height := New_Height;
      return (Success => True, Error_Key => Null_Unbounded_String);
   exception
      when Failure : others =>
         Files.Diagnostics.Note (Failure, "Files.File_System.Picture_Copying");
         if Stream_IO.Is_Open (File) then
            Stream_IO.Close (File);
         end if;
         return Refused ("error.picture.failed");
   end Copy_Picture;

end Files.File_System.Picture_Copying;
