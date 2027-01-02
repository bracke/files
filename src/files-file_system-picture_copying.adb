with Ada.Streams;
with Ada.Streams.Stream_IO;
with Ada.Strings.Unbounded;
with Ada.Unchecked_Deallocation;
with Files.Diagnostics;
with Files.Images.Stripping;
with Hostkit.Fs;

package body Files.File_System.Picture_Copying is

   use Ada.Strings.Unbounded;

   function Refused (Key : String) return Mutation_Result is
     ((Success => False, Error_Key => To_Unbounded_String (Key)));

   function Copy_Picture
     (Source : String;
      Target : String;
      Crop   : Files.Prompts.Crop_Area;
      Size   : Files.Prompts.Picture_Size;
      Format : Files.Images.Encoding.Picture_Format;
      Width  : out Natural;
      Height : out Natural)
      return Mutation_Result
   is
      use Ada.Streams;
      use type Files.Prompts.Crop_Kind;
      File    : Stream_IO.File_Type;
      Picture : Files.Images.Decoded_Image :=
        Files.Images.Decode_Image_To_Pixels (Source, Files.Images.Own_Size);
      Written : Boolean;
      Left, Top : Natural;
      New_Width, New_Height : Positive;
   begin
      Width := 0;
      Height := 0;
      if not Picture.Available or else Picture.Width = 0 or else Picture.Height = 0 then
         return Refused ("error.picture.unreadable");
      end if;
      if Crop.Kind /= Files.Prompts.No_Crop then
         Files.Prompts.Place_Crop (Crop, Picture.Width, Picture.Height, Left, Top, New_Width, New_Height);
         Picture := Files.Images.Encoding.Part_Of (Picture, Left, Top, New_Width, New_Height);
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

   function Copy_Without_Details (Source : String; Target : String) return Mutation_Result is
      use Ada.Streams;
      type Bytes_Access is access Stream_Element_Array;
      procedure Free is new Ada.Unchecked_Deallocation (Stream_Element_Array, Bytes_Access);

      --  The largest file that is read for this.
      Max_Picture_Bytes : constant := 512 * 1024 * 1024;

      File    : Stream_IO.File_Type;
      Data    : Bytes_Access;
      Last    : Stream_Element_Offset := 0;
      Written : Boolean;

      procedure Put (Bytes : Stream_Element_Array) is
      begin
         Stream_IO.Write (File, Bytes);
      end Put;
   begin
      Hostkit.Fs.Open_Stream (File, Stream_IO.In_File, Source);
      if Stream_IO.Size (File) in 1 .. Max_Picture_Bytes then
         Data := new Stream_Element_Array (1 .. Stream_Element_Offset (Stream_IO.Size (File)));
         while Last < Data'Last and then not Stream_IO.End_Of_File (File) loop
            Stream_IO.Read (File, Data (Last + 1 .. Data'Last), Last);
         end loop;
      end if;
      Stream_IO.Close (File);
      if Data = null or else Last < Data'Last then
         Free (Data);
         return Refused ("error.picture.unreadable");
      end if;
      Hostkit.Fs.Create_Stream (File, Stream_IO.Out_File, Target);
      Written := Files.Images.Stripping.Strip (Data.all, Put'Access);
      Stream_IO.Close (File);
      Free (Data);
      return
        (if Written then (Success => True, Error_Key => Null_Unbounded_String)
         else Refused ("error.picture.unreadable"));
   exception
      when Failure : others =>
         Files.Diagnostics.Note (Failure, "Files.File_System.Picture_Copying");
         if Stream_IO.Is_Open (File) then
            Stream_IO.Close (File);
         end if;
         Free (Data);
         return Refused ("error.picture.failed");
   end Copy_Without_Details;

end Files.File_System.Picture_Copying;
