with Ada.Containers;
with GNAT.OS_Lib;
with Files.Diagnostics;
with Files.IO.Fs_Primitives;
with Interfaces.C;
with Interfaces.C.Strings;
with System;
with System.Address_To_Access_Conversions;

package body Files.Images is

   use type Interfaces.C.int;
   use type Interfaces.C.unsigned_long;
   use type Interfaces.C.Strings.chars_ptr;
   use type System.Address;
   use type Ada.Streams.Stream_Element_Offset;

   subtype C_Int is Interfaces.C.int;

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

   function Loader_New return System.Address
     with Import, Convention => C, External_Name => "gdk_pixbuf_loader_new";

   function Loader_Write
     (Loader : System.Address;
      Buffer : System.Address;
      Count  : Interfaces.C.size_t;
      Error  : System.Address)
      return Interfaces.C.int
     with Import, Convention => C, External_Name => "gdk_pixbuf_loader_write";

   function Loader_Close
     (Loader : System.Address;
      Error  : System.Address)
      return Interfaces.C.int
     with Import, Convention => C, External_Name => "gdk_pixbuf_loader_close";

   function Loader_Get_Pixbuf (Loader : System.Address) return System.Address
     with Import, Convention => C, External_Name => "gdk_pixbuf_loader_get_pixbuf";

   procedure Loader_Set_Size
     (Loader : System.Address; Width, Height : C_Int)
     with Import, Convention => C, External_Name => "gdk_pixbuf_loader_set_size";

   function Signal_Connect_Data
     (Instance        : System.Address;
      Detailed_Signal : Interfaces.C.Strings.chars_ptr;
      Handler         : System.Address;
      Data            : System.Address;
      Destroy_Data    : System.Address;
      Flags           : Interfaces.C.int) return Interfaces.C.unsigned_long
     with Import, Convention => C, External_Name => "g_signal_connect_data";

   function Gdk_Pixbuf_Get_Width
     (Pixbuf : System.Address)
      return C_Int
   with Import, Convention => C, External_Name => "gdk_pixbuf_get_width";

   function Gdk_Pixbuf_Get_Height
     (Pixbuf : System.Address)
      return C_Int
   with Import, Convention => C, External_Name => "gdk_pixbuf_get_height";

   function Gdk_Pixbuf_Get_N_Channels
     (Pixbuf : System.Address)
      return C_Int
   with Import, Convention => C, External_Name => "gdk_pixbuf_get_n_channels";

   function Gdk_Pixbuf_Get_Rowstride
     (Pixbuf : System.Address)
      return C_Int
   with Import, Convention => C, External_Name => "gdk_pixbuf_get_rowstride";

   function Gdk_Pixbuf_Get_Pixels
     (Pixbuf : System.Address)
      return System.Address
   with Import, Convention => C, External_Name => "gdk_pixbuf_get_pixels";

   procedure G_Object_Unref
     (Object : System.Address)
   with Import, Convention => C, External_Name => "g_object_unref";

   --  Copy Pixbuf's pixels into Result as row-major RGBA bytes -- alpha from
   --  the source, or opaque when it has none -- after checking its layout.
   --  Result is left unavailable when Pixbuf is not one this reads (no
   --  pixels, not 3 or 4 channels, a row stride that does not fit).
   procedure Copy_Pixbuf_Rgba
     (Pixbuf : System.Address;
      Result : in out Decoded_Image)
   is
      type Pixel_Array is array (Natural range 0 .. 67_108_863) of aliased Interfaces.Unsigned_8;
      pragma Convention (C, Pixel_Array);
      package Pixel_Pointers is new System.Address_To_Access_Conversions (Pixel_Array);
      use type Pixel_Pointers.Object_Pointer;

      Width     : constant Natural := Natural (Gdk_Pixbuf_Get_Width (Pixbuf));
      Height    : constant Natural := Natural (Gdk_Pixbuf_Get_Height (Pixbuf));
      Channels  : constant Natural := Natural (Gdk_Pixbuf_Get_N_Channels (Pixbuf));
      Rowstride : constant Natural := Natural (Gdk_Pixbuf_Get_Rowstride (Pixbuf));
      Address   : constant System.Address := Gdk_Pixbuf_Get_Pixels (Pixbuf);
      Raw       : constant Pixel_Pointers.Object_Pointer := Pixel_Pointers.To_Pointer (Address);
   begin
      if Width = 0
        or else Height = 0
        or else Channels not in 3 .. 4
        or else Rowstride < Width * Channels
        or else Rowstride > Pixel_Array'Length / Height
        or else Address = System.Null_Address
        or else Raw = null
      then
         return;
      end if;

      Result.Pixels.Reserve_Capacity (Ada.Containers.Count_Type (Width * Height * 4));
      for Row in 0 .. Height - 1 loop
         for Column in 0 .. Width - 1 loop
            declare
               At_Source : constant Natural := Row * Rowstride + Column * Channels;
            begin
               Result.Pixels.Append (Raw.all (At_Source));
               Result.Pixels.Append (Raw.all (At_Source + 1));
               Result.Pixels.Append (Raw.all (At_Source + 2));
               --  Three channels means no alpha: opaque, not invisible.
               Result.Pixels.Append (if Channels = 4 then Raw.all (At_Source + 3) else 255);
            end;
         end loop;
      end loop;
      Result.Width := Width;
      Result.Height := Height;
      Result.Available := True;
   end Copy_Pixbuf_Rgba;

   --  Whether a declared extent is one a file decode accepts.
   function Within_Source_Bounds (Width, Height : Natural) return Boolean is
     (Width > 0 and then Height > 0
      and then Width <= Max_File_Source_Side and then Height <= Max_File_Source_Side
      and then Width <= Max_File_Source_Pixels / Height);

   --  What a file decode's loader is asked for, and what its header said:
   --  the longest side to scale to, and whether the declared extent was
   --  refused (Loader_Size_Prepared sets it).
   type Size_Request is record
      Limit   : C_Int := 0;
      Refused : C_Int := 0;
   end record
     with Convention => C;

   package Request_Pointers is new System.Address_To_Access_Conversions (Size_Request);

   use type Request_Pointers.Object_Pointer;

   --  A file decode's "size-prepared" handler: gdk-pixbuf allocates the full
   --  source while it decodes, so an extent past the file bounds is refused
   --  here, as the header declares it -- wherever in the file that header
   --  lies -- by asking for 0 x 0, which stops the loader before it
   --  allocates anything (gdk_pixbuf_get_file_info's own way of reading a
   --  size); a larger image within them is scaled down to Limit.
   procedure Loader_Size_Prepared
     (Loader : System.Address;
      Width, Height : C_Int;
      Data : System.Address)
     with Convention => C;

   procedure Loader_Size_Prepared
     (Loader : System.Address;
      Width, Height : C_Int;
      Data : System.Address)
   is separate;

   procedure Safe_Free
     (Pointer : in out Interfaces.C.Strings.chars_ptr);

   procedure Safe_Free
     (Pointer : in out Interfaces.C.Strings.chars_ptr) is separate;

   --  Whether a PNG's raw IHDR (in Head, the file's first bytes) declares an
   --  extent a file decode accepts, before any loader is made (not
   --  Image_Bytes_Extent, whose bounds are the in-memory ones). Any other
   --  format is left to the loader's own size-prepared (Loader_Size_Prepared).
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

   function Decode_Image_To_Pixels
     (Path     : String;
      Max_Size : Positive)
      return Decoded_Image
   is separate;

end Files.Images;
