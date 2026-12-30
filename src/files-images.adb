with GNAT.OS_Lib;
with Files.Diagnostics;
with Files.IO.Fs_Primitives;
with Imagelib;
with Interfaces;

package body Files.Images is

   use type Ada.Streams.Stream_Element_Offset;

   Max_Decode_Source_Bytes : constant Natural := 128 * 1024 * 1024;

   function U32_BE
     (Data  : Ada.Streams.Stream_Element_Array;
      First : Ada.Streams.Stream_Element_Offset)
      return Natural
   is
      Value : constant Long_Long_Integer :=
        Long_Long_Integer (Data (First)) * 16#100_0000#
        + Long_Long_Integer (Data (First + 1)) * 16#1_0000#
        + Long_Long_Integer (Data (First + 2)) * 16#100#
        + Long_Long_Integer (Data (First + 3));
   begin
      return Natural (Long_Long_Integer'Min (Value, Long_Long_Integer (Natural'Last)));
   end U32_BE;

   function U16_BE
     (Data  : Ada.Streams.Stream_Element_Array;
      First : Ada.Streams.Stream_Element_Offset)
      return Natural is (Natural (Data (First)) * 256 + Natural (Data (First + 1)));

   function PNG_Header
     (Data   : Ada.Streams.Stream_Element_Array;
      Width  : out Natural;
      Height : out Natural)
      return Boolean
   is
      use type Ada.Streams.Stream_Element_Array;
      --  The signature, then IHDR's length (13) and type.
      Start : constant Ada.Streams.Stream_Element_Array :=
        PNG_Magic & [0, 0, 0, 13]
        & [Character'Pos ('I'), Character'Pos ('H'), Character'Pos ('D'), Character'Pos ('R')];
   begin
      Width := 0;
      Height := 0;
      if Data'Length < 24 or else Data (Data'First .. Data'First + Start'Length - 1) /= Start then
         return False;
      end if;
      Width := U32_BE (Data, Data'First + 16);
      Height := U32_BE (Data, Data'First + 20);
      return True;
   end PNG_Header;

   function JPEG_Header
     (Width  : out Natural;
      Height : out Natural)
      return Boolean
   is
      Segment : Ada.Streams.Stream_Element_Array (1 .. 5);
      Last    : Ada.Streams.Stream_Element_Offset;
      Marker  : Ada.Streams.Stream_Element;
      Length  : Natural;
      use type Ada.Streams.Stream_Element;
   begin
      Width := 0;
      Height := 0;
      Read (Segment (1 .. 2), Last);
      if Last < 2 or else Segment (1) /= 16#FF# or else Segment (2) /= 16#D8# then
         return False;
      end if;
      loop
         Read (Segment (1 .. 1), Last);
         exit when Last < 1 or else Segment (1) /= 16#FF#;
         --  Fill bytes: any number of 16#FF# before the marker itself.
         loop
            Read (Segment (1 .. 1), Last);
            exit when Last < 1 or else Segment (1) /= 16#FF#;
         end loop;
         exit when Last < 1;
         Marker := Segment (1);

         --  A stuffed zero, a restart marker and TEM carry no length.
         if Marker /= 16#00# and then Marker not in 16#D0# .. 16#D7# and then Marker /= 16#01# then
            exit when Marker = 16#D9# or else Marker = 16#DA#;
            Read (Segment (1 .. 2), Last);
            exit when Last < 2;
            Length := U16_BE (Segment, 1);
            exit when Length < 2;
            if Marker in 16#C0# .. 16#C3# | 16#C5# .. 16#C7# | 16#C9# .. 16#CB# | 16#CD# .. 16#CF# then
               --  Precision, then height and width.
               Read (Segment (1 .. 5), Last);
               exit when Last < 5;
               Height := U16_BE (Segment, 2);
               Width := U16_BE (Segment, 4);
               return True;
            end if;
            exit when Length > 2 and then not Skip (Length - 2);
         end if;
      end loop;
      return False;
   end JPEG_Header;

   --  An imagelib image as a Decoded_Image (the same RGBA layout).
   function To_Decoded (Source : Imagelib.Image) return Decoded_Image is
      Result : Decoded_Image;
   begin
      Result.Pixels.Set_Length (Source.Pixels.Length);
      for I in 0 .. Natural (Source.Pixels.Length) - 1 loop
         Result.Pixels.Replace_Element
           (Result.Pixels.First_Index + I, Interfaces.Unsigned_8 (Source.Pixels.Element (I)));
      end loop;
      Result.Width     := Source.Width;
      Result.Height    := Source.Height;
      Result.Available := Source.Width > 0 and then Source.Height > 0;
      return Result;
   end To_Decoded;

   --  Whether a declared extent is one a file decode accepts.
   function Within_Source_Bounds (Width, Height : Natural) return Boolean is
     (Width > 0 and then Height > 0
      and then Width <= Max_File_Source_Side and then Height <= Max_File_Source_Side
      and then Width <= Max_File_Source_Pixels / Height);

   --  Whether a PNG's raw IHDR (in Head, the file's first bytes) declares an
   --  extent a file decode accepts (not Image_Bytes_Extent, whose bounds are
   --  the in-memory ones). Any other format is bounded by imagelib's own
   --  header check (Imagelib.Limits), before it allocates.
   function Declared_Extent_Allowed (Head : Ada.Streams.Stream_Element_Array) return Boolean is
      Width, Height : Natural;
   begin
      return not PNG_Header (Head, Width, Height) or else Within_Source_Bounds (Width, Height);
   end Declared_Extent_Allowed;

   function Image_Bytes_Extent
     (Data   : Ada.Streams.Stream_Element_Array;
      Width  : out Natural;
      Height : out Natural)
      return Boolean
   is separate;

   function Decode_Image_Bytes
     (Data : Ada.Streams.Stream_Element_Array)
      return Decoded_Image
   is separate;

   function Decode_Image_Data
     (Data     : Ada.Streams.Stream_Element_Array;
      Max_Size : Natural)
      return Decoded_Image
   is separate;

   function Decode_Image_To_Pixels
     (Path     : String;
      Max_Size : Natural)
      return Decoded_Image
   is separate;

end Files.Images;
