with Ada.Containers;
with Ada.Unchecked_Deallocation;
with Guikit.Picture_Scaling;
with Guikit.Shared_Bytes;
with Imagelib.Encoding;
with Interfaces;
with Jpeglib.Encoding;
with Jpeglib.Errors;
with Jpeglib.Images;
with Jpeglib.Results;
with Jpeglib.Streams;

package body Files.Images.Encoding is

   use Ada.Streams;

   function Scaled (Picture : Decoded_Image; Width, Height : Positive) return Decoded_Image is
     (if Picture.Width = Width and then Picture.Height = Height then Picture
      else
        (Available     => True,
         Width         => Width,
         Height        => Height,
         Pixels        =>
           Guikit.Shared_Bytes.To_Vector
             (Guikit.Picture_Scaling.Scaled
                (Guikit.Shared_Bytes.To_Shared (Picture.Pixels), Picture.Width, Picture.Height, Width, Height)),
         Source_Width  => Picture.Source_Width,
         Source_Height => Picture.Source_Height,
         others        => <>));

   function Part_Of (Picture : Decoded_Image; Left, Top : Natural; Width, Height : Positive) return Decoded_Image is
   begin
      return Result : Decoded_Image :=
        (Available => True, Width => Width, Height => Height,
         Source_Width => Width, Source_Height => Height, others => <>)
      do
         Result.Pixels.Reserve_Capacity (Ada.Containers.Count_Type (Width * Height * 4));
         for Row in Top .. Top + Height - 1 loop
            for Index in (Row * Picture.Width + Left) * 4 .. (Row * Picture.Width + Left + Width) * 4 - 1 loop
               Result.Pixels.Append (Picture.Pixels (Picture.Pixels.First_Index + Index));
            end loop;
         end loop;
      end return;
   end Part_Of;

   procedure Write_PNG (Stream : not null access Root_Stream_Type'Class; Picture : Decoded_Image) is
      Source : Imagelib.Image := Imagelib.Blank (Picture.Width, Picture.Height);
      To     : Natural := Source.Pixels.First_Index;
   begin
      for Value of Picture.Pixels loop
         Source.Pixels.Replace_Element (To, Stream_Element (Value));
         To := To + 1;
      end loop;
      Stream.Write (Imagelib.Encoding.To_PNG (Source));
   end Write_PNG;

   --  The JPEG encoder's output, handed on to a stream.
   type Stream_Access is access all Root_Stream_Type'Class;
   package Destinations is
      type Stream_Destination is limited new Jpeglib.Streams.Destination with record
         Target  : Stream_Access;
         Written : Jpeglib.Destination_Offset := 0;
      end record;

      overriding function Write
        (Object : in out Stream_Destination; Buffer : Jpeglib.Streams.Byte_Array)
         return Jpeglib.Streams.Destination_Result;
      overriding function Offset (Object : Stream_Destination) return Jpeglib.Destination_Offset is
        (Object.Written);
      overriding function Flush (Object : in out Stream_Destination) return Jpeglib.Errors.Error;
   end Destinations;

   package body Destinations is
      overriding function Write
        (Object : in out Stream_Destination; Buffer : Jpeglib.Streams.Byte_Array)
         return Jpeglib.Streams.Destination_Result
      is
         use type Jpeglib.Destination_Offset;
         Bytes : Stream_Element_Array (1 .. Buffer'Length);
      begin
         for Index in Buffer'Range loop
            Bytes (Stream_Element_Offset (Index - Buffer'First + 1)) := Stream_Element (Buffer (Index));
         end loop;
         Object.Target.Write (Bytes);
         Object.Written := Object.Written + Buffer'Length;
         return (Count => Buffer'Length, others => <>);
      end Write;

      overriding function Flush (Object : in out Stream_Destination) return Jpeglib.Errors.Error is
        (Jpeglib.Errors.Make (Jpeglib.Errors.No_Error));
   end Destinations;

   function Write_JPEG (Stream : not null access Root_Stream_Type'Class; Picture : Decoded_Image) return Boolean is
      use type Interfaces.Unsigned_32;
      procedure Free is new Ada.Unchecked_Deallocation
        (Jpeglib.Streams.Byte_Array, Jpeglib.Streams.Byte_Array_Access);
      Input  : Jpeglib.Streams.Byte_Array_Access :=
        new Jpeglib.Streams.Byte_Array (1 .. Picture.Width * Picture.Height * 3);
      Target : aliased Destinations.Stream_Destination := (Target => Stream.all'Unchecked_Access, others => <>);
      Coder  : Jpeglib.Encoding.Encoder;
      From   : Natural := Picture.Pixels.First_Index;
      To     : Positive := 1;
   begin
      while To < Input'Last loop
         declare
            Opacity : constant Interfaces.Unsigned_32 :=
              Interfaces.Unsigned_32 (Interfaces.Unsigned_8'(Picture.Pixels (From + 3)));
         begin
            for Channel in 0 .. 2 loop
               --  Over white, as paper shows through.
               Input (To + Channel) :=
                 Jpeglib.Byte
                   ((Interfaces.Unsigned_32 (Interfaces.Unsigned_8'(Picture.Pixels (From + Channel)))
                      * Opacity
                     + 255 * (255 - Opacity) + 127) / 255);
            end loop;
         end;
         From := From + 4;
         To := To + 3;
      end loop;
      Jpeglib.Encoding.Initialize
        (Coder, Target'Unchecked_Access, (Preset => Jpeglib.Encoding.Photo_Preset, others => <>));
      return Written : constant Boolean :=
        Jpeglib.Results.Succeeded
          (Jpeglib.Encoding.Encode_Image
             (Coder,
              (Descriptor =>
                 (Width            => Jpeglib.Image_Width (Picture.Width),
                  Height           => Jpeglib.Image_Height (Picture.Height),
                  Format           => Jpeglib.Images.RGB_24,
                  Stride           => Jpeglib.Row_Stride (Picture.Width * 3),
                  Accessible_Bytes => Jpeglib.Byte_Count (Input'Length)),
               Storage    => Input)))
      do
         Free (Input);
      end return;
   exception
      when others =>
         Free (Input);
         raise;
   end Write_JPEG;

   function Write
     (Stream  : not null access Ada.Streams.Root_Stream_Type'Class;
      Picture : Decoded_Image;
      Format  : Picture_Format) return Boolean is
   begin
      case Format is
         when PNG_Format =>
            Write_PNG (Stream, Picture);
            return True;
         when JPEG_Format =>
            return Write_JPEG (Stream, Picture);
      end case;
   end Write;

end Files.Images.Encoding;
