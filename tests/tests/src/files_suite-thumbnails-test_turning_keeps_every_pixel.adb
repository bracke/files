with Ada.Streams;
with Files.Hex_Text;
with Files.Images.Turning;
with Imagelib.Encoding;
separate (Files_Suite.Thumbnails)
   --  A turned picture is the same picture: each pixel where the turn puts
   --  it, for an interlaced PNG of one bit, of a palette and of full colour, for
   --  a PNG large enough to be worked on by several tasks,
   --  and for a JPEG with no orientation, with one, and with an EXIF block
   --  that has none. What is no such picture, or is cut short, is refused.
   procedure Test_Turning_Keeps_Every_Pixel (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Ada.Streams;

      One_Bit : constant String :=
           "89504e470d0a1a0a0000000d494844520000000d0000000b0100000001fbce0a5a0000000467414d410000b18f0bfc61"
         & "050000002374455874436f6d6d656e7400616e20616e63696c6c617279206368756e6b2c20736b6970706564775788ff"
         & "0000001d4944415478da636060746038c078802180e101e302a6050cdb189f31dd623060f4948d7e8f0000001d494441"
         & "5460ca61b663c961f8c1b0498051773793b601f3a94616c51b003fd10d92a992b22c0000000049454e44ae426082";

      Palette : constant String :=
           "89504e470d0a1a0a0000000d494844520000000d0000000b0203000001aedbdf640000000467414d410000b18f0bfc61"
         & "050000002374455874436f6d6d656e7400616e20616e63696c6c617279206368756e6b2c20736b6970706564775788ff"
         & "0000000c504c54459a569a404c55ea4d455228813762abc8000000274944415478da014400bbff007001200080018000"
         & "3d00a801e802440038b80115b7023d08009c7001454b02481216e1000000284944415470800388a704b49000adf00061"
         & "c1aa8001182d609b023c347c0003721e88ea04fc9506007c5e146ca759ff5e0000000049454e44ae426082";

      Colour : constant String :=
           "89504e470d0a1a0a0000000d49484452000000030000000208020000016511c1db0000000467414d410000b18f0bfc61"
         & "050000002374455874436f6d6d656e7400616e20616e63696c6c617279206368756e6b2c20736b6970706564775788ff"
         & "0000000d4944415478da63606060675800c40140ccb458c3c10000000e4944415490c21e90c2be20851d0019f1033741"
         & "179ae50000000049454e44ae426082";

      Photo : constant String :=
           "ffd8ffe000104a46494600010100000100010000ffdb0043000201010101010201010102020202020403020202020504"
         & "040304060506060605060606070908060709070606080b08090a0a0a0a0a06080b0c0b0a0c090a0a0affc0000b080010"
         & "001801011100ffc4001f0000010501010101010100000000000000000102030405060708090a0bffc400b51000020103"
         & "03020403050504040000017d01020300041105122131410613516107227114328191a1082342b1c11552d1f024336272"
         & "82090a161718191a25262728292a3435363738393a434445464748494a535455565758595a636465666768696a737475"
         & "767778797a838485868788898a92939495969798999aa2a3a4a5a6a7a8a9aab2b3b4b5b6b7b8b9bac2c3c4c5c6c7c8c9"
         & "cad2d3d4d5d6d7d8d9dae1e2e3e4e5e6e7e8e9eaf1f2f3f4f5f6f7f8f9faffda0008010100003f00fcdef047ecbe3e4f"
         & "f403ff007c57b07827f65e1f27fc4bb3ff0000af5ff047ecbc3e4ff8969ffbe2bd6fc11fb2f1f93fe25a3fef8af60f04"
         & "7ecbc7e4ff00896ffe395ec1e08fd97cfc9fe81ff8e57fffd9";

      --  An EXIF segment whose one entry is the picture's width.
      Width_Only : constant String :=
        "ffe10022457869660000" & "4d4d002a00000008" & "0001" & "010000030000000100080000" & "00000000";

      function Bytes (Hex : String) return Stream_Element_Array is
         Result : Stream_Element_Array (1 .. Hex'Length / 2);
         From   : Positive := Hex'First;
      begin
         for Value of Result loop
            Value :=
              Stream_Element
                (Files.Hex_Text.Digit_Value (Hex (From)) * 16 + Files.Hex_Text.Digit_Value (Hex (From + 1)));
            From := From + 2;
         end loop;
         return Result;
      end Bytes;

      --  Data turned; empty when it is refused.
      function Turned
        (Data : Stream_Element_Array; Turns : Files.Images.Turning.Quarter_Turns) return Stream_Element_Array
      is
         Result : Stream_Element_Array (1 .. 100_000);
         Last   : Stream_Element_Offset := 0;

         procedure Put (Piece : Stream_Element_Array) is
         begin
            Result (Last + 1 .. Last + Piece'Length) := Piece;
            Last := Last + Piece'Length;
         end Put;

         Done : constant Boolean := Files.Images.Turning.Turn (Data, Turns, Put'Access);
      begin
         Assert (Done = (Last > 0), "a refused picture is not half written");
         return Result (1 .. Last);
      end Turned;

      function Decoded (Data : Stream_Element_Array) return Files.Images.Decoded_Image is
        (Files.Images.Decode_Image_Data (Data, Files.Images.Own_Size));

      --  A PNG of more than a megabyte of pixels, no two rows or columns alike.
      function Large return Stream_Element_Array is
         Picture : Imagelib.Image;
      begin
         Picture.Width := 640;
         Picture.Height := 500;
         for Y in 0 .. Picture.Height - 1 loop
            for X in 0 .. Picture.Width - 1 loop
               Picture.Pixels.Append (Stream_Element (X mod 256));
               Picture.Pixels.Append (Stream_Element (Y mod 256));
               Picture.Pixels.Append (Stream_Element (X / 256 + 16 * (Y / 256)));
               Picture.Pixels.Append (255);
            end loop;
         end loop;
         return Imagelib.Encoding.To_PNG (Picture);
      end Large;

      procedure Check (Name : String; Data : Stream_Element_Array) is
         Before : constant Files.Images.Decoded_Image := Decoded (Data);
      begin
         Assert (Before.Available, Name & " is read");
         for Turns in Files.Images.Turning.Quarter_Turns loop
            declare
               Bytes_After : constant Stream_Element_Array := Turned (Data, Turns);
               After       : constant Files.Images.Decoded_Image := Decoded (Bytes_After);
               Same        : Boolean := True;
            begin
               Assert (After.Available, Name & " turned is read");
               Assert
                 (After.Width = (if Turns = 2 then Before.Width else Before.Height)
                  and then After.Height = (if Turns = 2 then Before.Height else Before.Width),
                  Name & " has its sides turned");
               for Y in 0 .. Before.Height - 1 loop
                  for X in 0 .. Before.Width - 1 loop
                     declare
                        To_X : constant Natural :=
                          (case Turns is when 1 => Before.Height - 1 - Y, when 2 => Before.Width - 1 - X, when 3 => Y);
                        To_Y : constant Natural :=
                          (case Turns is when 1 => X, when 2 => Before.Height - 1 - Y, when 3 => Before.Width - 1 - X);
                     begin
                        for Part in 0 .. 3 loop
                           Same := Same and then
                             Before.Pixels (Before.Pixels.First_Index + 4 * (Y * Before.Width + X) + Part)
                             = After.Pixels (After.Pixels.First_Index + 4 * (To_Y * After.Width + To_X) + Part);
                        end loop;
                     end;
                  end loop;
               end loop;
               Assert (Same, Name & " keeps every pixel, turned" & Turns'Image);
               --  And on from there, back to where it was.
               Assert
                 (Files.Types.Byte_Vectors."="
                    (Decoded (Turned (Bytes_After, 4 - Turns)).Pixels,
                     Before.Pixels),
                  Name & " turned back is as it was");
            end;
         end loop;
      end Check;
   begin
      Check ("a one-bit PNG", Bytes (One_Bit));
      Check ("a palette PNG", Bytes (Palette));
      Check ("a colour PNG", Bytes (Colour));
      Check ("a large PNG", Large);
      Check ("a JPEG", Bytes (Photo));
      Check ("a JPEG already turned", Turned (Bytes (Photo), 1));
      Check ("a JPEG whose EXIF gives no orientation",
             Bytes (Photo (1 .. 4) & Width_Only & Photo (5 .. Photo'Last)));

      Assert (Turned (Bytes ("474946383961"), 1)'Length = 0, "a GIF is refused");
      Assert (Turned (Bytes (Colour (1 .. Colour'Last - 40)), 1)'Length = 0, "a PNG cut short is refused");
      Assert (Turned (Bytes (Photo (1 .. 60)), 1)'Length = 0, "a JPEG cut short is refused");
   end Test_Turning_Keeps_Every_Pixel;
