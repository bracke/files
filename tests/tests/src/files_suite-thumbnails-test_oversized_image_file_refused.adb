with Ada.Strings.Fixed;
with Files.Images;
separate (Files_Suite.Thumbnails)
   --  A valid 1 x 1 PNG decodes from a file; the same file with only its IHDR
   --  size patched to 40000 x 40000 (CRC recomputed, image data unchanged) is
   --  refused. The loader would read the patched file as far as the real one,
   --  so the refusal comes from the header check before decoding. Quick Look
   --  and the gdk-pixbuf thumbnail writer both decode through this path. A
   --  real 4K screenshot, past the in-memory (emoji) pixel bound, still
   --  decodes: the file bounds apply.
   procedure Test_Oversized_Image_File_Refused (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Interfaces.Unsigned_32;
      use type Ada.Streams.Stream_Element_Offset;
      --  Generated with zlib: signature, IHDR, one IDAT (one red pixel), IEND.
      Small_Hex : constant String :=
        "89504e470d0a1a0a0000000d49484452000000010000000108060000001f15c489"
        & "0000000d49444154789c63f8cfc0f01f00050001ff89993d1d0000000049454e44ae426082";
      Huge_Hex  : constant String :=
        "89504e470d0a1a0a0000000d4948445200009c4000009c400806000000510c0e05"
        & "0000000d49444154789c63f8cfc0f01f00050001ff89993d1d0000000049454e44ae426082";
      Small     : constant String := Join (Root, "small.png");
      Huge      : constant String := Join (Root, "huge.png");
      Screen    : constant String := Join (Root, "screen.png");
      Width     : constant := 3840;
      Height    : constant := 2160;
      Decoded   : Files.Images.Decoded_Image;

      function Bytes (Hex : String) return String is
         Result : String (1 .. Hex'Length / 2);
      begin
         for Index in Result'Range loop
            Result (Index) := Character'Val
              (Integer'Value ("16#" & Hex (Hex'First + 2 * (Index - 1) .. Hex'First + 2 * Index - 1) & "#"));
         end loop;
         return Result;
      end Bytes;

      function Big_Endian (Value : Interfaces.Unsigned_32) return String is
        [Character'Val (Natural (Interfaces.Shift_Right (Value, 24) and 16#FF#)),
         Character'Val (Natural (Interfaces.Shift_Right (Value, 16) and 16#FF#)),
         Character'Val (Natural (Interfaces.Shift_Right (Value, 8) and 16#FF#)),
         Character'Val (Natural (Value and 16#FF#))];

      --  A PNG chunk: length, type, data, and the CRC-32 of type and data.
      function Chunk (Kind, Data : String) return String is
         Crc : Interfaces.Unsigned_32 := 16#FFFF_FFFF#;
      begin
         for Item of String'(Kind & Data) loop
            Crc := Crc xor Interfaces.Unsigned_32 (Character'Pos (Item));
            for Bit in 1 .. 8 loop
               Crc :=
                 (if (Crc and 1) = 1 then Interfaces.Shift_Right (Crc, 1) xor 16#EDB8_8320#
                  else Interfaces.Shift_Right (Crc, 1));
            end loop;
         end loop;
         return Big_Endian (Interfaces.Unsigned_32 (Data'Length)) & Kind & Data & Big_Endian (Crc xor 16#FFFF_FFFF#);
      end Chunk;
   begin
      Reset_Root;
      Write_Binary_File (Small, Bytes (Small_Hex));
      Write_Binary_File (Huge, Bytes (Huge_Hex));
      Assert (Bytes (Small_Hex)'Length = Bytes (Huge_Hex)'Length, "the patched file differs only in its header");

      --  A solid grey 3840 x 2160 PNG, its scanlines zlib-compressed a row
      --  at a time, so no buffer holds the whole image.
      declare
         --  Every scanline: filter byte 0 (none), then one grey byte a pixel.
         Row        : constant Ada.Streams.Stream_Element_Array (1 .. Width + 1) := [1 => 0, others => 128];
         Output     : Ada.Streams.Stream_Element_Array (1 .. 64 * 1024);
         Out_Last   : Ada.Streams.Stream_Element_Offset;
         In_Last    : Ada.Streams.Stream_Element_Offset;
         Filter     : Zlib.Compression_Filter_Type;
         Image_Data : Unbounded_String;

         procedure Take_Output is
         begin
            for Index in Output'First .. Out_Last loop
               Append (Image_Data, Character'Val (Output (Index)));
            end loop;
         end Take_Output;
      begin
         Zlib.Deflate_Init (Filter, Mode => Zlib.Fixed);
         for Line in 1 .. Height loop
            declare
               First : Ada.Streams.Stream_Element_Offset := Row'First;
            begin
               while First <= Row'Last loop
                  Zlib.Compress (Filter, Row (First .. Row'Last), In_Last, Output, Out_Last);
                  Take_Output;
                  First := In_Last + 1;
               end loop;
            end;
         end loop;
         for Attempt in 1 .. 10_000 loop
            Zlib.Compress_Flush (Filter, Output, Out_Last, Zlib.Finish);
            Take_Output;
            exit when Zlib.Compress_Stream_End (Filter);
         end loop;
         Assert (Zlib.Compress_Stream_End (Filter), "the screenshot's pixels compress");
         Zlib.Compress_Close (Filter);
         Write_Binary_File
           (Screen,
            Bytes ("89504e470d0a1a0a")
            --  Width, height, bit depth 8, greyscale, deflate, no filter, no interlace.
            & Chunk ("IHDR", Big_Endian (Width) & Big_Endian (Height) & Bytes ("0800000000"))
            & Chunk ("IDAT", To_String (Image_Data))
            & Chunk ("IEND", ""));
      end;

      Decoded := Files.Images.Decode_Image_To_Pixels (Small, 256);
      Assert (Decoded.Available and then Decoded.Width = 1 and then Decoded.Height = 1,
              "the 1 x 1 PNG decodes from its file");

      Decoded := Files.Images.Decode_Image_To_Pixels (Screen, 256);
      Assert (Decoded.Available, "a 3840 x 2160 PNG decodes: past the in-memory pixel bound, within the file bound");
      Assert (Decoded.Width <= 256 and then Decoded.Height <= 256 and then Decoded.Width > Decoded.Height,
              "and it is scaled to fit, keeping its shape");

      Decoded := Files.Images.Decode_Image_To_Pixels (Small, 256);
      Assert (not Decoded.Extent_Refused, "a small image passes the header check");
      Decoded := Files.Images.Decode_Image_To_Pixels (Screen, 256);
      Assert (not Decoded.Extent_Refused, "a 4K screenshot passes the header check");

      Decoded := Files.Images.Decode_Image_To_Pixels (Huge, 256);
      Assert (not Decoded.Available, "the same PNG declaring 40000 x 40000 pixels is refused");
      --  Its one pixel of data would fail a decode anyway: only the reason
      --  shows the header check, not the decoder, refused it.
      Assert (Decoded.Extent_Refused, "the refusal comes from the declared extent, before any decoder");
      Files_Suite.Support.Assert_Equal
        (Natural (Decoded.Pixels.Length), 0, "a refused image file carries no pixels");

      --  Another format's header is refused by the loader's own
      --  size-prepared (asking for 0 x 0 stops it before it allocates),
      --  wherever in the file that header lies. A TIFF whose directory sits
      --  past the first 64 KiB declares 12000 x 12000 pixels there: refused
      --  where the host reads TIFF at all (its 2 x 2 twin decoding says so).
      declare
         function Le16 (Value : Natural) return String is
           ([Character'Val (Value mod 256), Character'Val (Value / 256 mod 256)]);
         function Le32 (Value : Natural) return String is (Le16 (Value mod 65_536) & Le16 (Value / 65_536));

         Directory_At : constant := 70_000;

         --  An 8-bit grey TIFF of Side x Side whose one strip (four bytes)
         --  is at 8 and whose directory is at Directory_At.
         function Tiff (Side : Natural) return String is
            function Short (Tag, Value : Natural) return String is
              (Le16 (Tag) & Le16 (3) & Le32 (1) & Le16 (Value) & Le16 (0));
            function Long (Tag, Value : Natural) return String is (Le16 (Tag) & Le16 (4) & Le32 (1) & Le32 (Value));
            Head : constant String :=
              "II*" & Character'Val (0) & Le32 (Directory_At) & [1 .. 4 => Character'Val (90)];
         begin
            return Head & [1 .. Directory_At - Head'Length => Character'Val (0)]
              & Le16 (9) & Long (256, Side) & Long (257, Side) & Short (258, 8) & Short (259, 1) & Short (262, 1)
              & Long (273, 8) & Short (277, 1) & Long (278, Side) & Long (279, 4) & Le32 (0);
         end Tiff;

         Small_Tiff : constant String := Join (Root, "small.tif");
         Huge_Tiff  : constant String := Join (Root, "huge.tif");
         Readable   : Boolean;
      begin
         Write_Binary_File (Small_Tiff, Tiff (2));
         Write_Binary_File (Huge_Tiff, Tiff (12_000));
         Decoded := Files.Images.Decode_Image_To_Pixels (Small_Tiff, 256);
         Readable := Decoded.Available;
         Assert (not Decoded.Extent_Refused, "a 2 x 2 TIFF passes the header check");
         Decoded := Files.Images.Decode_Image_To_Pixels (Huge_Tiff, 256);
         Assert (not Decoded.Available, "a TIFF declaring 12000 x 12000 pixels past its first block is not decoded");
         if Readable then
            Assert (Decoded.Extent_Refused,
                    "where TIFF is read, a header past the first 64 KiB is refused by its declared extent");
         end if;
      end;

      --  JPEG, which every gdk-pixbuf build reads: an 8 x 8 grey one, and the
      --  same with its frame header patched to 40000 x 40000. A host that
      --  cannot read it says so (Skip) rather than pass with nothing checked.
      declare
         Small_Jpeg_Hex : constant String :=
           "ffd8ffe000104a46494600010100000100010000ffdb004300a06e788c7864a0"
           & "8c828cb4aaa0bef0fffff0dcdcf0ffffffffffffffffffffffffffffffffffff"
           & "ffffffffffffffffffffffffffffffffffffffffffffffffffffc0000b080008"
           & "000801011100ffc40014000100000000000000000000000000000000ffc40014"
           & "100100000000000000000000000000000000ffda0008010100003f003fffd9";
         --  The frame header (SOF0, length 11, precision 8), then its height
         --  and width: 0008 0008 become 9c40 9c40.
         Frame         : constant Positive := Ada.Strings.Fixed.Index (Small_Jpeg_Hex, "ffc0000b08") + 10;
         Huge_Jpeg_Hex : constant String :=
           Small_Jpeg_Hex (Small_Jpeg_Hex'First .. Frame - 1) & "9c409c40"
           & Small_Jpeg_Hex (Frame + 8 .. Small_Jpeg_Hex'Last);
         Small_Jpeg : constant String := Join (Root, "small.jpg");
         Huge_Jpeg  : constant String := Join (Root, "huge.jpg");
      begin
         Write_Binary_File (Small_Jpeg, Bytes (Small_Jpeg_Hex));
         Write_Binary_File (Huge_Jpeg, Bytes (Huge_Jpeg_Hex));
         Decoded := Files.Images.Decode_Image_To_Pixels (Small_Jpeg, 256);
         if not Decoded.Available then
            Files_Suite.Support.Skip
              ("Test_Oversized_Image_File_Refused", "this gdk-pixbuf build reads no JPEG");
            return;
         end if;
         Assert (Decoded.Width = 8 and then Decoded.Height = 8, "the 8 x 8 JPEG decodes at its size");
         Decoded := Files.Images.Decode_Image_To_Pixels (Huge_Jpeg, 256);
         Assert (not Decoded.Available, "a JPEG declaring 40000 x 40000 pixels is not decoded");
         Assert (Decoded.Extent_Refused, "the JPEG's refusal comes from its declared extent, before any allocation");
      end;
   end Test_Oversized_Image_File_Refused;
