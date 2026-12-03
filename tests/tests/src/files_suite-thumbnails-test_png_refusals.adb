with Interfaces;
with Files.Images;
with Files.Images.Png;
separate (Files_Suite.Thumbnails)
   --  The in-Ada PNG reader decodes only 8-bit, non-interlaced RGB or RGBA,
   --  and refuses everything else so the full decoder gets the file: each
   --  case changes one thing about a 2 x 2 image it decodes.
   procedure Test_Png_Refusals (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);

      Signature : constant String :=
        Byte (16#89#) & "PNG" & Byte (16#0D#) & Byte (16#0A#) & Byte (16#1A#) & Byte (16#0A#);

      --  Rows of Width pixels, each row led by filter type Filter.
      function Rows
        (Channels : Positive;
         Width    : Natural := 2;
         Count    : Natural := 2;
         Filter   : Natural := 0) return String
      is
         Row    : constant String := Byte (Filter) & [1 .. Width * Channels => Byte (16#40#)];
         Result : Unbounded_String;
      begin
         for Ignored in 1 .. Count loop
            Append (Result, Row);
         end loop;
         return To_String (Result);
      end Rows;

      function Header
        (Depth      : Natural := 8;
         Color_Type : Natural := 2;
         Interlace  : Natural := 0;
         Width      : Natural := 2;
         Height     : Natural := 2) return String is
        (Chunk ("IHDR", Be32 (Interfaces.Unsigned_32 (Width)) & Be32 (Interfaces.Unsigned_32 (Height))
                        & Byte (Depth) & Byte (Color_Type) & Byte (0) & Byte (0)
                        & Byte (Interlace)));

      Too_Wide : constant Natural := Files.Images.Max_Source_Side + 1;

      --  A PNG from its IHDR, the chunks before IDAT, the raster and the
      --  chunks after it.
      function Png
        (Ihdr    : String := Header;
         Before  : String := "";
         Raster  : String := Rows (3);
         After   : String := "") return String is
        (Signature & Ihdr & Before & Chunk ("IDAT", Stored_Zlib_Stream (Raster)) & After & Chunk ("IEND", ""));

      type Case_Entry is record
         Name    : Unbounded_String;
         Data    : Unbounded_String;
         Decodes : Boolean;
         Width   : Natural;
         Height  : Natural;
      end record;

      function Entry_Of
        (Name, Data : String; Decodes : Boolean := False; Width, Height : Natural := 2) return Case_Entry is
        ((To_Unbounded_String (Name), To_Unbounded_String (Data), Decodes, Width, Height));

      Widest : constant Natural := Files.Images.Max_Source_Side;

      Plain     : constant String := Png;
      Bad_Crc   : String := Plain;
      RGB_Rows  : constant String := Rows (3);
      One_Row   : constant String := RGB_Rows (RGB_Rows'First .. RGB_Rows'First + 6);
      Cases     : constant array (Positive range <>) of Case_Entry :=
        [Entry_Of ("8-bit RGB", Plain, Decodes => True),
         Entry_Of ("8-bit RGBA", Png (Header (Color_Type => 6), Raster => Rows (4)), Decodes => True),
         Entry_Of ("an ancillary chunk", Png (Before => Chunk ("teXt", "a" & Byte (0) & "b")), Decodes => True),
         --  Each row filter the format defines is decoded; only one past
         --  them is refused (below).
         Entry_Of ("Sub-filtered rows", Png (Raster => Rows (3, Filter => 1)), Decodes => True),
         Entry_Of ("Up-filtered rows", Png (Raster => Rows (3, Filter => 2)), Decodes => True),
         Entry_Of ("Average-filtered rows", Png (Raster => Rows (3, Filter => 3)), Decodes => True),
         Entry_Of ("Paeth-filtered rows", Png (Raster => Rows (3, Filter => 4)), Decodes => True),
         --  The side bound itself is decoded; only one past it is refused.
         Entry_Of ("a side of Max_Source_Side",
                   Png (Header (Width => Widest, Height => 1), Raster => Rows (3, Width => Widest, Count => 1)),
                   Decodes => True, Width => Widest, Height => 1),
         Entry_Of ("Adam7 interlacing", Png (Header (Interlace => 1))),
         Entry_Of ("a palette", Png (Header (Color_Type => 3), Before => Chunk ("PLTE", [1 .. 3 => Byte (0)]),
                                     Raster => Rows (1))),
         Entry_Of ("grey", Png (Header (Color_Type => 0), Raster => Rows (1))),
         Entry_Of ("16-bit samples", Png (Header (Depth => 16), Raster => Rows (6))),
         Entry_Of ("an unknown critical chunk", Png (Before => Chunk ("QUUX", "x"))),
         Entry_Of ("tRNS after the image data", Png (After => Chunk ("tRNS", [1 .. 6 => Byte (0)]))),
         Entry_Of ("a raster one row short", Png (Raster => One_Row)),
         Entry_Of ("a raster a byte long", Png (Raster => Rows (3) & Byte (0))),
         Entry_Of ("no IEND", Plain (Plain'First .. Plain'Last - 12)),
         Entry_Of ("bytes after IEND", Plain & Byte (0)),
         Entry_Of ("not a PNG signature", "GIF89a" & Plain (Plain'First + 6 .. Plain'Last)),
         Entry_Of ("a row filter type past 4", Png (Raster => Rows (3, Filter => 5))),
         Entry_Of ("a zero width", Png (Header (Width => 0), Raster => Rows (3, Width => 0))),
         Entry_Of ("a zero height", Png (Header (Height => 0), Raster => Rows (3, Count => 0))),
         --  Within the pixel bound, one side past the side bound.
         Entry_Of ("a side past Max_Source_Side",
                   Png (Header (Width => Too_Wide, Height => 1), Raster => Rows (3, Width => Too_Wide, Count => 1)))];
   begin
      --  The IHDR chunk's CRC is bytes 30 .. 33 of the file.
      Bad_Crc (Bad_Crc'First + 32) := Character'Val ((Character'Pos (Bad_Crc (Bad_Crc'First + 32)) + 1) mod 256);
      declare
         Ignored : Files.Images.Png.Raster;
      begin
         Assert (not Files.Images.Png.Decode (Bad_Crc, Ignored), "a chunk with a bad CRC is refused");
      end;

      for Item of Cases loop
         declare
            Image   : Files.Images.Png.Raster;
            Decoded : constant Boolean := Files.Images.Png.Decode (To_String (Item.Data), Image);
         begin
            Assert (Decoded = Item.Decodes,
                    To_String (Item.Name) & (if Item.Decodes then " is decoded" else " is refused"));
            if Decoded then
               Assert (Image.Width = Item.Width and then Image.Height = Item.Height
                       and then Natural (Image.Pixels.Length) = Item.Width * Item.Height * 4,
                       To_String (Item.Name) & " decodes to" & Item.Width'Image & " x" & Item.Height'Image
                       & " RGBA");
            end if;
         end;
      end loop;
   end Test_Png_Refusals;
