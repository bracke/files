package body Files.Images.Stripping is

   use Ada.Streams;

   --  Text as the bytes a file names a part by.
   function Bytes_Of (Text : String) return Stream_Element_Array is
   begin
      return Result : Stream_Element_Array (1 .. Text'Length) do
         for Index in Text'Range loop
            Result (Stream_Element_Offset (Index - Text'First + 1)) := Character'Pos (Text (Index));
         end loop;
      end return;
   end Bytes_Of;

   --  The number in Data (First .. First + Count - 1), or the largest when it
   --  is larger than that or not all there.
   function Number
     (Data  : Stream_Element_Array;
      First : Stream_Element_Offset;
      Count : Stream_Element_Offset;
      Big   : Boolean := True) return Stream_Element_Offset
   is
      Result : Stream_Element_Offset := 0;
   begin
      if First < Data'First or else First > Data'Last - Count + 1 then
         return Stream_Element_Offset (Natural'Last);
      end if;
      for Step in 0 .. Count - 1 loop
         Result :=
           Result * 256 + Stream_Element_Offset (Data (First + (if Big then Step else Count - 1 - Step)));
      end loop;
      return Stream_Element_Offset'Min (Result, Stream_Element_Offset (Natural'Last));
   end Number;

   --  Which way up the TIFF block of an EXIF part says the picture is: 1, as
   --  it lies, when it says nothing that can be read.
   function Orientation_In (Block : Stream_Element_Array) return Stream_Element_Offset is
      Big : constant Boolean :=
        Block'Length >= 2 and then Block (Block'First) = Character'Pos ('M');
      Directory, Count, Value : Stream_Element_Offset;
   begin
      if Block'Length < 14 or else Number (Block, Block'First + 2, 2, Big) /= 42 then
         return 1;
      end if;
      Directory := Number (Block, Block'First + 4, 4, Big);
      if Directory > Block'Length - 2 then
         return 1;
      end if;
      Count := Number (Block, Block'First + Directory, 2, Big);
      for Index in 0 .. Count - 1 loop
         declare
            Place : constant Stream_Element_Offset := Block'First + Directory + 2 + 12 * Index;
         begin
            exit when Place > Block'Last - 11;
            if Number (Block, Place, 2, Big) = 16#0112# then
               Value := Number (Block, Place + 8, 2, Big);
               return (if Value in 1 .. 8 then Value else 1);
            end if;
         end;
      end loop;
      return 1;
   end Orientation_In;

   --  A TIFF block that says which way up the picture is and nothing else.
   function Orientation_Block (Value : Stream_Element_Offset) return Stream_Element_Array is
     ([Character'Pos ('M'), Character'Pos ('M'), 0, 42, 0, 0, 0, 8,
       0, 1, 16#01#, 16#12#, 0, 3, 0, 0, 0, 1, 0, Stream_Element (Value), 0, 0, 0, 0, 0, 0]);

   Exif_Mark : constant Stream_Element_Array := Bytes_Of ("Exif") & [0, 0];

   function Strip_JPEG
     (Data : Stream_Element_Array;
      Put  : not null access procedure (Bytes : Stream_Element_Array)) return Boolean
   is
      Place : Stream_Element_Offset := Data'First + 2;

      function Names (First : Stream_Element_Offset; Mark : Stream_Element_Array) return Boolean is
        (First + Mark'Length - 1 <= Data'Last and then Data (First .. First + Mark'Length - 1) = Mark);
   begin
      Put (Data (Data'First .. Data'First + 1));
      loop
         if Place + 3 > Data'Last or else Data (Place) /= 16#FF# then
            return False;
         elsif Data (Place + 1) = 16#FF# then
            --  A fill byte before the marker.
            Place := Place + 1;
         elsif Data (Place + 1) = 16#DA# then
            exit;
         else
            declare
               Kind : constant Stream_Element := Data (Place + 1);
               Last : constant Stream_Element_Offset := Place + 1 + Number (Data, Place + 2, 2);
            begin
               if Last < Place + 3 or else Last > Data'Last then
                  return False;
               elsif Kind = 16#E1# and then Names (Place + 4, Exif_Mark) then
                  declare
                     Upright : constant Stream_Element_Offset :=
                       Orientation_In (Data (Place + 4 + Exif_Mark'Length .. Last));
                  begin
                     if Upright /= 1 then
                        declare
                           Block : constant Stream_Element_Array := Exif_Mark & Orientation_Block (Upright);
                        begin
                           Put ([16#FF#, 16#E1#, 0, Stream_Element (Block'Length + 2)] & Block);
                        end;
                     end if;
                  end;
               elsif Kind in 16#E0# | 16#EE#
                 or else (Kind = 16#E2# and then Names (Place + 4, Bytes_Of ("ICC_PROFILE")))
                 or else Kind not in 16#E1# .. 16#EF# | 16#FE#
               then
                  --  What a reader needs: the density, the colours and the picture.
                  Put (Data (Place .. Last));
               end if;
               Place := Last + 1;
            end;
         end if;
      end loop;

      --  The picture, to its end mark: what some cameras put behind it -- a
      --  film, a larger picture's places -- is not it. In the packed picture
      --  FF is followed by 00 or a restart mark; between its scans are tables.
      declare
         First : constant Stream_Element_Offset := Place;
      begin
         while Place < Data'Last loop
            if Data (Place) = 16#FF# and then Data (Place + 1) = 16#D9# then
               Put (Data (First .. Place + 1));
               return True;
            elsif Data (Place) = 16#FF# and then Data (Place + 1) not in 0 | 16#FF# | 16#01# | 16#D0# .. 16#D7# then
               declare
                  Length : constant Stream_Element_Offset := Number (Data, Place + 2, 2);
               begin
                  exit when Length < 2 or else Length > Data'Last - Place - 1;
                  Place := Place + 2 + Length;
               end;
            else
               Place := Place + 1;
            end if;
         end loop;
         --  Cut short: readers show what there is.
         Put (Data (First .. Data'Last));
         return True;
      end;
   end Strip_JPEG;

   function Strip_PNG
     (Data : Stream_Element_Array;
      Put  : not null access procedure (Bytes : Stream_Element_Array)) return Boolean
   is
      Place : Stream_Element_Offset := Data'First + 8;
   begin
      Put (Data (Data'First .. Place - 1));
      loop
         declare
            Length : constant Stream_Element_Offset := Number (Data, Place, 4);
            Last   : constant Stream_Element_Offset := Place + 11 + Length;
         begin
            if Last > Data'Last then
               return False;
            end if;
            declare
               Name : constant Stream_Element_Array := Data (Place + 4 .. Place + 7);
            begin
               if Name not in Bytes_Of ("tEXt") | Bytes_Of ("zTXt") | Bytes_Of ("iTXt") | Bytes_Of ("tIME")
                            | Bytes_Of ("eXIf")
               then
                  Put (Data (Place .. Last));
               end if;
               if Name = Bytes_Of ("IEND") then
                  return True;
               end if;
            end;
            Place := Last + 1;
         end;
      end loop;
   end Strip_PNG;

   function Strip
     (Data : Stream_Element_Array;
      Put  : not null access procedure (Bytes : Stream_Element_Array))
      return Boolean
   is
      Width, Height : Natural;
   begin
      return
        (if Data'Length < 12 then False
         elsif PNG_Header (Data, Width, Height) then Strip_PNG (Data, Put)
         elsif Data (Data'First .. Data'First + 1) = [16#FF#, 16#D8#] then Strip_JPEG (Data, Put)
         else False);
   end Strip;

end Files.Images.Stripping;
