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

   package C_Int_Pointers is new System.Address_To_Access_Conversions (C_Int);

   use type C_Int_Pointers.Object_Pointer;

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

   --  Whether a declared extent is one a file decode accepts.
   function Within_Source_Bounds (Width, Height : Natural) return Boolean is
     (Width > 0 and then Height > 0
      and then Width <= Max_File_Source_Side and then Height <= Max_File_Source_Side
      and then Width <= Max_File_Source_Pixels / Height);

   --  The size a loader's header parse declares, as Probe_Size_Prepared
   --  notes it.
   type Probe_Extent is record
      Width  : C_Int := 0;
      Height : C_Int := 0;
   end record
     with Convention => C;

   package Probe_Pointers is new System.Address_To_Access_Conversions (Probe_Extent);

   use type Probe_Pointers.Object_Pointer;

   --  A probe loader's "size-prepared" handler: note the declared size and
   --  ask for one pixel, so the probe allocates nothing of the source.
   procedure Probe_Size_Prepared
     (Loader : System.Address;
      Width, Height : C_Int;
      Data : System.Address)
     with Convention => C;

   procedure Probe_Size_Prepared
     (Loader : System.Address;
      Width, Height : C_Int;
      Data : System.Address)
   is
      Extent : constant Probe_Pointers.Object_Pointer := Probe_Pointers.To_Pointer (Data);
   begin
      if Extent /= null then
         Extent.Width := Width;
         Extent.Height := Height;
      end if;
      Loader_Set_Size (Loader, 1, 1);
   exception
      --  Never let an Ada exception cross the C callback boundary.
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Images");
   end Probe_Size_Prepared;

   --  gdk-pixbuf allocates the full source while consuming the stream, before
   --  the post-decode checks run: refuse a file whose header declares more
   --  than the file bounds. Head is the file's first bytes; a PNG is measured
   --  from its raw IHDR (not Image_Bytes_Extent, whose bounds are the
   --  in-memory ones), any other format by a probe loader fed only Head (its
   --  header parse declares the size, and the probe asks for one pixel, so
   --  nothing of the source is allocated -- and no path is opened by the C
   --  library's rules). A format no loader recognizes, or whose header lies
   --  past Head, is left to the loader.
   function Declared_Extent_Allowed (Head : Ada.Streams.Stream_Element_Array) return Boolean is
      Width, Height : Natural;
      Probe         : System.Address;
      Extent        : aliased Probe_Extent;
      Signal        : Interfaces.C.Strings.chars_ptr;
      Ignored       : Interfaces.C.int;
      pragma Unreferenced (Ignored);
   begin
      if PNG_Header (Head, Width, Height) then
         return Within_Source_Bounds (Width, Height);
      end if;
      if Head'Length = 0 then
         return True;
      end if;
      Probe := Loader_New;
      if Probe = System.Null_Address then
         return True;
      end if;
      Signal := Interfaces.C.Strings.New_String ("size-prepared");
      if Signal_Connect_Data (Probe, Signal, Probe_Size_Prepared'Address, Extent'Address, System.Null_Address, 0)
        /= 0
      then
         Ignored := Loader_Write (Probe, Head (Head'First)'Address, Interfaces.C.size_t (Head'Length),
                                  System.Null_Address);
      end if;
      Safe_Free (Signal);
      Ignored := Loader_Close (Probe, System.Null_Address);
      G_Object_Unref (Probe);
      if Extent.Width <= 0 or else Extent.Height <= 0 then
         return True;
      end if;
      return Within_Source_Bounds (Natural (Extent.Width), Natural (Extent.Height));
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
