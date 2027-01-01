package body Files.Images.Turning.JPEG is

   use Ada.Streams;

   --  As EXIF counts them: 1 upright, 3 upside down, 6 and 8 a quarter turn;
   --  2, 7, 4 and 5 the same turns of the mirrored picture.
   subtype Orientation is Positive range 1 .. 8;

   --  What an orientation becomes as the picture is turned a quarter clockwise.
   Quarter_On : constant array (Orientation) of Orientation := [6, 7, 8, 5, 2, 3, 4, 1];

   --  The tag's number, and the bytes of one directory entry.
   Orientation_Tag : constant := 16#0112#;
   Entry_Size      : constant := 12;

   Exif_Mark : constant Stream_Element_Array (1 .. 6) :=
     [Character'Pos ('E'), Character'Pos ('x'), Character'Pos ('i'), Character'Pos ('f'), 0, 0];

   --  The most bytes a segment holds after its two length bytes.
   Max_Segment_Body : constant := 65_533;

   function Turned (Value : Natural; Turns : Quarter_Turns) return Orientation is
      --  A value out of range means upright to every reader.
      Result : Orientation := (if Value in Orientation then Value else 1);
   begin
      for Quarter in 1 .. Turns loop
         Result := Quarter_On (Result);
      end loop;
      return Result;
   end Turned;

   --  Value in Count bytes, in the byte order asked for.
   function Number_Bytes (Value : Natural; Count : Positive; Big : Boolean) return Stream_Element_Array is
      Left   : Natural := Value;
      Result : Stream_Element_Array (1 .. Stream_Element_Offset (Count));
   begin
      for Index in Result'Range loop
         Result (if Big then Result'Last - Index + 1 else Index) := Stream_Element (Left mod 256);
         Left := Left / 256;
      end loop;
      return Result;
   end Number_Bytes;

   --  An orientation's directory entry: one short, padded to four bytes.
   function Orientation_Entry (Value : Orientation; Big : Boolean) return Stream_Element_Array is
     (Number_Bytes (Orientation_Tag, 2, Big) & Number_Bytes (3, 2, Big) & Number_Bytes (1, 4, Big)
      & Number_Bytes (Value, 2, Big) & [0, 0]);

   --  A marker segment of these contents, as APP1.
   function APP1 (Contents : Stream_Element_Array) return Stream_Element_Array is
     ([16#FF#, 16#E1#] & Number_Bytes (Contents'Length + 2, 2, Big => True) & Contents)
     with Pre => Contents'Length <= Max_Segment_Body;

   --  Contents -- an EXIF segment's, its mark first -- with the picture
   --  turned: the orientation it gives replaced, or one added. Empty when it
   --  cannot be read or has no room left.
   function Turned_Exif (Contents : Stream_Element_Array; Turns : Quarter_Turns) return Stream_Element_Array is
      Nothing : constant Stream_Element_Array (1 .. 0) := [others => 0];
      Tiff    : constant Stream_Element_Offset := Contents'First + Exif_Mark'Length;
      Big     : Boolean;

      --  The number in the Count bytes From bytes into the TIFF block; too
      --  large a one reads as the largest.
      function Number (From : Stream_Element_Offset; Count : Positive) return Natural is
         Result : Long_Long_Integer := 0;
      begin
         for Step in 0 .. Stream_Element_Offset (Count) - 1 loop
            Result :=
              Result * 256
              + Long_Long_Integer
                  (Contents (Tiff + From + (if Big then Step else Stream_Element_Offset (Count) - 1 - Step)));
         end loop;
         return Natural (Long_Long_Integer'Min (Result, Long_Long_Integer (Natural'Last)));
      end Number;

      Size : constant Stream_Element_Offset := Contents'Last - Tiff + 1;
   begin
      if Size < 8 then
         return Nothing;
      elsif Contents (Tiff .. Tiff + 1) = [Character'Pos ('M'), Character'Pos ('M')] then
         Big := True;
      elsif Contents (Tiff .. Tiff + 1) = [Character'Pos ('I'), Character'Pos ('I')] then
         Big := False;
      else
         return Nothing;
      end if;
      if Number (2, 2) /= 42 or else Stream_Element_Offset (Number (4, 4)) > Size - 2 then
         return Nothing;
      end if;
      declare
         Directory : constant Stream_Element_Offset := Stream_Element_Offset (Number (4, 4));
         Count     : constant Natural := Number (Directory, 2);
         First     : constant Stream_Element_Offset := Directory + 2;
         After     : constant Stream_Element_Offset := First + Entry_Size * Stream_Element_Offset (Count);
         --  Where the orientation's entry belongs: entries are in the order
         --  of their tags.
         Place     : Stream_Element_Offset := First;
      begin
         --  The entries, and the offset of the next directory behind them.
         if After + 4 > Size then
            return Nothing;
         end if;
         while Place < After and then Number (Place, 2) < Orientation_Tag loop
            Place := Place + Entry_Size;
         end loop;
         if Place < After and then Number (Place, 2) = Orientation_Tag then
            return Result : Stream_Element_Array := Contents do
               Result (Tiff + Place .. Tiff + Place + Entry_Size - 1) :=
                 Orientation_Entry (Turned (Number (Place + 8, 2), Turns), Big);
            end return;
         end if;

         --  None yet. Everything in the block is found by its place, so
         --  nothing is moved: a directory with one entry more goes behind it
         --  all, and the header names that one.
         declare
            Padding : constant Stream_Element_Array (1 .. Size mod 2) := [others => 0];
            Result  : Stream_Element_Array :=
              Contents & Padding & Number_Bytes (Count + 1, 2, Big)
              & Contents (Tiff + First .. Tiff + Place - 1)
              & Orientation_Entry (Turned (1, Turns), Big)
              & Contents (Tiff + Place .. Tiff + After + 3);
         begin
            if Result'Length > Max_Segment_Body then
               return Nothing;
            end if;
            Result (Result'First + Exif_Mark'Length + 4 .. Result'First + Exif_Mark'Length + 7) :=
              Number_Bytes (Natural (Size + Padding'Length), 4, Big);
            return Result;
         end;
      end;
   end Turned_Exif;

   --  An EXIF segment's contents that say the orientation and nothing else.
   function New_Exif (Turns : Quarter_Turns) return Stream_Element_Array is
     (Exif_Mark & [Character'Pos ('M'), Character'Pos ('M')]
      & Number_Bytes (42, 2, Big => True) & Number_Bytes (8, 4, Big => True)
      & Number_Bytes (1, 2, Big => True) & Orientation_Entry (Turned (1, Turns), Big => True)
      & Number_Bytes (0, 4, Big => True));

   function Turn
     (Data  : Stream_Element_Array;
      Turns : Quarter_Turns;
      Put   : not null access procedure (Bytes : Stream_Element_Array))
      return Boolean
   is
      --  The EXIF segment there is, from its marker to its end; none yet.
      Old_First : Stream_Element_Offset := 0;
      Old_Last  : Stream_Element_Offset := -1;
      --  Where a new one goes: first, or behind the JFIF segment, which
      --  claims that place too.
      New_Place : Stream_Element_Offset := Data'First + 2;
      At_Marker : Stream_Element_Offset := Data'First + 2;
      Pictured  : Boolean := False;
   begin
      if Data'Length < 4 or else Data (Data'First .. Data'First + 1) /= [16#FF#, 16#D8#] then
         return False;
      end if;

      --  The segments up to the picture's first scan.
      while not Pictured loop
         if At_Marker + 3 > Data'Last or else Data (At_Marker) /= 16#FF# then
            return False;
         elsif Data (At_Marker + 1) = 16#FF# then
            --  A fill byte before the marker.
            At_Marker := At_Marker + 1;
         elsif Data (At_Marker + 1) = 16#DA# then
            Pictured := True;
         else
            declare
               Length : constant Stream_Element_Offset :=
                 Stream_Element_Offset (Data (At_Marker + 2)) * 256 + Stream_Element_Offset (Data (At_Marker + 3));
               Last   : constant Stream_Element_Offset := At_Marker + 1 + Length;
            begin
               if Length < 2 or else Last > Data'Last then
                  return False;
               elsif Data (At_Marker + 1) = 16#E0# and then At_Marker = Data'First + 2 then
                  New_Place := Last + 1;
               elsif Data (At_Marker + 1) = 16#E1# and then Old_First = 0
                 and then Length >= 2 + Exif_Mark'Length
                 and then Data (At_Marker + 4 .. At_Marker + 3 + Exif_Mark'Length) = Exif_Mark
               then
                  Old_First := At_Marker;
                  Old_Last := Last;
               end if;
               At_Marker := Last + 1;
            end;
         end if;
      end loop;

      if Old_First = 0 then
         Put (Data (Data'First .. New_Place - 1));
         Put (APP1 (New_Exif (Turns)));
         Put (Data (New_Place .. Data'Last));
         return True;
      end if;
      declare
         Contents : constant Stream_Element_Array := Turned_Exif (Data (Old_First + 4 .. Old_Last), Turns);
      begin
         if Contents'Length = 0 then
            return False;
         end if;
         Put (Data (Data'First .. Old_First - 1));
         Put (APP1 (Contents));
         Put (Data (Old_Last + 1 .. Data'Last));
         return True;
      end;
   end Turn;

end Files.Images.Turning.JPEG;
