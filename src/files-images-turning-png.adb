with Ada.Unchecked_Deallocation;
with Files.Diagnostics;
with Imagelib.Unpacking;
with Interfaces;
with System.Multiprocessors;
with Zlib;

package body Files.Images.Turning.PNG is

   use Ada.Streams;
   use type Interfaces.Unsigned_32;
   use type Zlib.Byte;
   use type Zlib.Status_Code;

   type Bytes_Access is access Zlib.Byte_Array;
   procedure Free is new Ada.Unchecked_Deallocation (Zlib.Byte_Array, Bytes_Access);

   type Stream_Access is access Stream_Element_Array;
   procedure Free is new Ada.Unchecked_Deallocation (Stream_Element_Array, Stream_Access);

   --  The most bytes the picture may hold unpacked: the most pixels files
   --  decodes, at eight bytes each.
   Max_Unpacked : constant := Long_Long_Integer (Max_File_Source_Pixels) * 8;

   --  How a picture's pixels lie: rows of whole bytes, each behind a byte
   --  that says how it is filtered.
   type Layout is record
      Width, Height : Positive;
      Bits          : Positive;
   end record;

   --  The bytes of a row, without its filter byte.
   function Row_Bytes (Lay : Layout) return Positive is
     (Positive ((Long_Long_Integer (Lay.Width) * Long_Long_Integer (Lay.Bits) + 7) / 8));

   function Size_Of (Lay : Layout) return Long_Long_Integer is
     (Long_Long_Integer (Row_Bytes (Lay) + 1) * Long_Long_Integer (Lay.Height));

   --  The bytes a filter looks back for the pixel to the left.
   function Step_Of (Bits : Positive) return Positive is (Positive'Max (1, Bits / 8));

   --  PNG's guess at a byte from those left, above, and above left.
   function Paeth (Left, Above, Corner : Zlib.Byte) return Zlib.Byte is
      Guess  : constant Integer := Integer (Left) + Integer (Above) - Integer (Corner);
      By_Left   : constant Natural := abs (Guess - Integer (Left));
      By_Above  : constant Natural := abs (Guess - Integer (Above));
      By_Corner : constant Natural := abs (Guess - Integer (Corner));
   begin
      return
        (if By_Left <= By_Above and then By_Left <= By_Corner then Left
         elsif By_Above <= By_Corner then Above
         else Corner);
   end Paeth;

   --  A byte as filter Kind guesses it from its neighbours.
   function Guessed (Kind : Zlib.Byte; Left, Above, Corner : Zlib.Byte) return Zlib.Byte is
     (case Kind is
         when 1      => Left,
         when 2      => Above,
         when 3      => Zlib.Byte ((Natural (Left) + Natural (Above)) / 2),
         when 4      => Paeth (Left, Above, Corner),
         when others => 0);

   --  Undo the filters of the rows from First in Rows; False for a filter
   --  there is none of.
   function Unfiltered (Rows : in out Zlib.Byte_Array; First : Natural; Lay : Layout) return Boolean is
      Row  : constant Positive := Row_Bytes (Lay);
      Step : constant Positive := Step_Of (Lay.Bits);
   begin
      for Y in 0 .. Lay.Height - 1 loop
         declare
            Start : constant Natural := First + Y * (Row + 1);
            Kind  : constant Zlib.Byte := Rows (Start);
         begin
            if Kind > 4 then
               return False;
            elsif Kind /= 0 then
               for X in 1 .. Row loop
                  Rows (Start + X) := Rows (Start + X) + Guessed
                    (Kind,
                     Left   => (if X > Step then Rows (Start + X - Step) else 0),
                     Above  => (if Y > 0 then Rows (Start + X - Row - 1) else 0),
                     Corner => (if Y > 0 and then X > Step then Rows (Start + X - Row - 1 - Step) else 0));
               end loop;
            end if;
         end;
      end loop;
      return True;
   end Unfiltered;

   --  Filter each row of Plain into Rows with what leaves the smallest
   --  numbers, which packs best: on several tasks, each its own rows, as a
   --  row's filter reads only the plain ones.
   procedure Filter (Plain : Zlib.Byte_Array; Rows : in out Zlib.Byte_Array; Lay : Layout) is
      Row   : constant Positive := Row_Bytes (Lay);
      Step  : constant Positive := Step_Of (Lay.Bits);
      --  More tasks than this gain nothing, nor does one for fewer bytes.
      Most  : constant := 8;
      Least : constant := 256 * 1024;
      Count : constant Positive :=
        Positive'Max
          (1, Natural'Min
                (Natural'Min (Most, Lay.Height),
                 Natural'Min (Positive (System.Multiprocessors.Number_Of_CPUs), Plain'Length / Least)));

      type Neighbours is record
         Value, Left, Above, Corner : Zlib.Byte;
      end record;

      --  The byte at X of row Y, and those a filter guesses it from.
      function Look (Y : Natural; X : Positive) return Neighbours with Inline;

      function Look (Y : Natural; X : Positive) return Neighbours is
         At_X : constant Natural := Y * (Row + 1) + X;
      begin
         return
           (Value  => Plain (At_X),
            Left   => (if X > Step then Plain (At_X - Step) else 0),
            Above  => (if Y > 0 then Plain (At_X - Row - 1) else 0),
            Corner => (if Y > 0 and then X > Step then Plain (At_X - Row - 1 - Step) else 0));
      end Look;

      function Left_Over (Kind : Zlib.Byte; Seen : Neighbours) return Zlib.Byte is
        (Seen.Value - Guessed (Kind, Seen.Left, Seen.Above, Seen.Corner)) with Inline;

      --  How far from nothing a byte is, either way round.
      function Distance (Value : Zlib.Byte) return Natural is
        (if Value < 128 then Natural (Value) else 256 - Natural (Value)) with Inline;

      procedure Filter_Row (Y : Natural) is
         Sums : array (Zlib.Byte range 0 .. 4) of Natural := [others => 0];
         Best : Zlib.Byte := 0;
      begin
         for X in 1 .. Row loop
            declare
               Seen : constant Neighbours := Look (Y, X);
            begin
               Sums (0) := Sums (0) + Distance (Seen.Value);
               Sums (1) := Sums (1) + Distance (Left_Over (1, Seen));
               Sums (2) := Sums (2) + Distance (Left_Over (2, Seen));
               Sums (3) := Sums (3) + Distance (Left_Over (3, Seen));
               Sums (4) := Sums (4) + Distance (Left_Over (4, Seen));
            end;
         end loop;
         for Kind in Zlib.Byte range 1 .. 4 loop
            if Sums (Kind) < Sums (Best) then
               Best := Kind;
            end if;
         end loop;
         Rows (Y * (Row + 1)) := Best;
         for X in 1 .. Row loop
            Rows (Y * (Row + 1) + X) := Left_Over (Best, Look (Y, X));
         end loop;
      end Filter_Row;

      --  Whether a part's rows were all written.
      Done : array (1 .. Count) of Boolean := [others => False];

      task type Worker (Part : Positive);

      task body Worker is
         function Top (Number : Natural) return Natural is
           (Natural (Long_Long_Integer (Lay.Height) * Long_Long_Integer (Number) / Long_Long_Integer (Count)));
      begin
         for Y in Top (Part - 1) .. Top (Part) - 1 loop
            Filter_Row (Y);
         end loop;
         Done (Part) := True;
      exception
         when Swallowed : others =>
            Files.Diagnostics.Note (Swallowed, "Files.Images.Turning.PNG");
      end Worker;

   begin
      declare
         type Worker_Access is access Worker;
         Workers : array (1 .. Count) of Worker_Access;
      begin
         --  Left once every task has ended.
         for Part in Workers'Range loop
            Workers (Part) := new Worker (Part);
         end loop;
      end;
      if not (for all Ended of Done => Ended) then
         --  Why is noted already; the picture is refused.
         raise Program_Error;
      end if;
   end Filter;

   --  Copy Count pixels of Size bytes each, one after the other in Source
   --  from From on, to Target from To on, each Apart bytes from the last.
   procedure Copy_Span
     (Source : Zlib.Byte_Array; From : Natural; Target : in out Zlib.Byte_Array; To, Count : Natural;
      Apart  : Integer; Size : Positive)
   is
      Read  : Natural := From;
      Write : Integer := To;
   begin
      for Pixel in 1 .. Count loop
         for Part in 0 .. Size - 1 loop
            Target (Write + Part) := Source (Read + Part);
         end loop;
         Read := Read + Size;
         Write := Write + Apart;
      end loop;
   end Copy_Span;

   --  Copy the pixel at From_X, From_Y of Source's rows (from First on) to
   --  To_X, To_Y of Target's, for pixels smaller than a byte.
   procedure Copy_Pixel
     (Source : Zlib.Byte_Array; First : Natural; Source_Lay : Layout; From_X, From_Y : Natural;
      Target : in out Zlib.Byte_Array; Target_Lay : Layout; To_X, To_Y : Natural)
   is
      Bits     : constant Positive := Source_Lay.Bits;
      From_Row : constant Natural := First + From_Y * (Row_Bytes (Source_Lay) + 1) + 1;
      To_Row   : constant Natural := To_Y * (Row_Bytes (Target_Lay) + 1) + 1;
      Each     : constant Positive := 8 / Bits;
      Scale    : constant array (Natural range 0 .. 7) of Zlib.Byte := [1, 2, 4, 8, 16, 32, 64, 128];
      Value    : constant Zlib.Byte :=
        Source (From_Row + From_X / Each) / Scale ((Each - 1 - From_X mod Each) * Bits) mod 2 ** Bits;
   begin
      --  Target starts as zeros, and each of its pixels is set once.
      Target (To_Row + To_X / Each) :=
        Target (To_Row + To_X / Each) + Value * Scale ((Each - 1 - To_X mod Each) * Bits);
   end Copy_Pixel;

   --  Rows as a zlib stream, in Packed: compressed on several tasks, as a
   --  photo's pixels are many. Null unless Status is Ok.
   procedure Pack (Rows : Zlib.Byte_Array; Packed : out Stream_Access; Status : out Zlib.Status_Code) is
      Header : constant Zlib.Byte_Array := [16#78#, 16#9C#];
      --  Blocks end at a sync flush, a few bytes each, which the bound for
      --  one stream does not count.
      Room   : Stream_Access := new Stream_Element_Array
        (1 .. Stream_Element_Offset (Zlib.Deflate_Bound (Rows'Length) + Rows'Length / 512 + 1024));
      Filled : Stream_Element_Offset := 0;
      Next   : Natural := Rows'First;

      procedure Read (Bytes : out Zlib.Byte_Array; Count : out Natural) is
      begin
         Count := Natural'Min (Bytes'Length, Rows'Last - Next + 1);
         Bytes (Bytes'First .. Bytes'First + Count - 1) := Rows (Next .. Next + Count - 1);
         Next := Next + Count;
      end Read;

      procedure Write (Bytes : Zlib.Byte_Array) is
      begin
         for Index in Bytes'Range loop
            Room (Filled + 1 + Stream_Element_Offset (Index - Bytes'First)) := Stream_Element (Bytes (Index));
         end loop;
         Filled := Filled + Bytes'Length;
      end Write;

      --  The stream's checksum of Rows, its bytes the highest first.
      function Trailer return Zlib.Byte_Array is
         Low   : Natural := 1;
         High  : Natural := 0;
      begin
         for Value of Rows loop
            Low := (Low + Natural (Value)) mod 65_521;
            High := (High + Low) mod 65_521;
         end loop;
         return
           [Zlib.Byte (High / 256), Zlib.Byte (High mod 256), Zlib.Byte (Low / 256), Zlib.Byte (Low mod 256)];
      end Trailer;
   begin
      Packed := null;
      Write (Header);
      Zlib.Deflate_Raw_Stream
        (Read'Access, Write'Access, Status,
         Workers => Positive'Min (8, Positive (System.Multiprocessors.Number_Of_CPUs)), Mode => Zlib.Dynamic);
      if Status = Zlib.Ok then
         Write (Trailer);
         Packed := new Stream_Element_Array'(Room (1 .. Filled));
      end if;
      Free (Room);
   exception
      when others =>
         Free (Room);
         raise;
   end Pack;

   --  PNG's checksum so far, State, taken on over Bytes; it starts as all ones
   --  and is written inverted.
   function Checksum
     (State : Interfaces.Unsigned_32; Bytes : Stream_Element_Array) return Interfaces.Unsigned_32
   is
      type Checksum_Table is array (Stream_Element) of Interfaces.Unsigned_32;

      function Made return Checksum_Table is
      begin
         return Table : Checksum_Table do
            for Index in Table'Range loop
               Table (Index) := Interfaces.Unsigned_32 (Index);
               for Bit in 1 .. 8 loop
                  Table (Index) :=
                    (if (Table (Index) and 1) = 1
                     then Interfaces.Shift_Right (Table (Index), 1) xor 16#EDB8_8320#
                     else Interfaces.Shift_Right (Table (Index), 1));
               end loop;
            end loop;
         end return;
      end Made;

      Table  : constant Checksum_Table := Made;
      Result : Interfaces.Unsigned_32 := State;
      Index  : Stream_Element;
   begin
      for Byte of Bytes loop
         Index := Stream_Element (Result and 255) xor Byte;
         Result := Interfaces.Shift_Right (Result, 8) xor Table (Index);
      end loop;
      return Result;
   end Checksum;

   function Big_Endian (Value : Interfaces.Unsigned_32) return Stream_Element_Array is
     ([Stream_Element (Interfaces.Shift_Right (Value, 24) and 255),
       Stream_Element (Interfaces.Shift_Right (Value, 16) and 255),
       Stream_Element (Interfaces.Shift_Right (Value, 8) and 255),
       Stream_Element (Value and 255)]);

   function Chunk_Name (Text : String) return Stream_Element_Array is
     ([Character'Pos (Text (Text'First)), Character'Pos (Text (Text'First + 1)),
       Character'Pos (Text (Text'First + 2)), Character'Pos (Text (Text'First + 3))])
     with Pre => Text'Length = 4;

   function Turn
     (Data  : Stream_Element_Array;
      Turns : Quarter_Turns;
      Put   : not null access procedure (Bytes : Stream_Element_Array))
      return Boolean
   is
      type Chunk is record
         --  Its length field's first byte, and its checksum's last.
         First, Last : Stream_Element_Offset;
      end record;

      --  The chunk at First; Last before First when it is cut short.
      function Chunk_At (First : Stream_Element_Offset) return Chunk is
         Length : constant Natural := (if First + 11 > Data'Last then 0 else U32_BE (Data, First));
      begin
         return
           (if First + 11 > Data'Last or else Stream_Element_Offset (Length) > Data'Last - First - 11
            then (First, First - 1)
            else (First, First + 11 + Stream_Element_Offset (Length)));
      end Chunk_At;

      function Is_Named (Item : Chunk; Name : String) return Boolean is
        (Data (Item.First + 4 .. Item.First + 7) = Chunk_Name (Name));

      --  Write a chunk of Name and Contents.
      procedure Put_Chunk (Name : String; Contents : Stream_Element_Array) is
      begin
         Put (Big_Endian (Interfaces.Unsigned_32 (Contents'Length)) & Chunk_Name (Name));
         Put (Contents);
         Put (Big_Endian (not Checksum (Checksum (16#FFFF_FFFF#, Chunk_Name (Name)), Contents)));
      end Put_Chunk;

      First_Chunk : constant Stream_Element_Offset := Data'First + PNG_Magic'Length;
      Header      : constant Chunk := Chunk_At (First_Chunk);
      Odd         : constant Boolean := Turns /= 2;

      Packed, Unpacked_Rows : Stream_Access;
      Rows, Turned_Rows     : Bytes_Access;

      procedure Release is
      begin
         Free (Packed);
         Free (Unpacked_Rows);
         Free (Rows);
         Free (Turned_Rows);
      end Release;

      --  The picture's packed bytes joined into Packed, and the walk's check
      --  of the whole file: False when it is cut short or animated.
      function Gathered return Boolean is
         At_Chunk : Stream_Element_Offset := First_Chunk;
         Total    : Stream_Element_Offset := 0;
         Filled   : Stream_Element_Offset := 0;
         Ended    : Boolean := False;
      begin
         while not Ended loop
            declare
               Item : constant Chunk := Chunk_At (At_Chunk);
            begin
               if Item.Last < Item.First or else Is_Named (Item, "acTL") then
                  return False;
               elsif Is_Named (Item, "IDAT") then
                  Total := Total + Item.Last - Item.First - 11;
               end if;
               Ended := Is_Named (Item, "IEND");
               At_Chunk := Item.Last + 1;
            end;
         end loop;
         if Total = 0 then
            return False;
         end if;
         Packed := new Stream_Element_Array (1 .. Total);
         At_Chunk := First_Chunk;
         while Filled < Total loop
            declare
               Item : constant Chunk := Chunk_At (At_Chunk);
            begin
               if Is_Named (Item, "IDAT") then
                  Packed (Filled + 1 .. Filled + Item.Last - Item.First - 11) := Data (Item.First + 8 .. Item.Last - 4);
                  Filled := Filled + Item.Last - Item.First - 11;
               end if;
               At_Chunk := Item.Last + 1;
            end;
         end loop;
         return True;
      end Gathered;

      Width, Height : Natural;
   begin
      if not PNG_Header (Data, Width, Height)
        or else Header.Last < Header.First
        or else not Within_Source_Bounds (Width, Height)
      then
         return False;
      end if;
      declare
         Depth   : constant Natural := Natural (Data (Header.First + 16));
         Colour  : constant Natural := Natural (Data (Header.First + 17));
         Passes  : constant Natural := Natural (Data (Header.First + 20));
         --  The numbers a pixel has, by the kind of colour; 0 for none.
         Numbers : constant Natural :=
           (case Colour is when 0 | 3 => 1, when 2 => 3, when 4 => 2, when 6 => 4, when others => 0);

         type Pass is record
            Left, Top, Across, Down : Natural;
         end record;
         type Pass_List is array (Positive range <>) of Pass;

         --  Where each pass of an interlaced picture starts and how far
         --  apart its pixels lie; a plain picture is one pass of them all.
         Plain      : constant Pass_List := [(0, 0, 1, 1)];
         Interlaced : constant Pass_List :=
           [(0, 0, 8, 8), (4, 0, 8, 8), (0, 4, 4, 8), (2, 0, 4, 4), (0, 2, 2, 4), (1, 0, 2, 2), (0, 1, 1, 2)];
         Order      : constant Pass_List := (if Passes = 1 then Interlaced else Plain);

         --  How many pixels of a side of Size a pass takes.
         function Taken (Size, From, Step : Natural) return Natural is
           (if Size <= From then 0 else (Size - From + Step - 1) / Step);

         Whole    : Layout;
         Result   : Layout;
         Unpacked : Long_Long_Integer := 0;
         Status   : Zlib.Status_Code;
         At_Row   : Natural := 0;
      begin
         if Numbers = 0 or else Passes > 1
           or else Depth not in 1 | 2 | 4 | 8 | 16
           or else (Depth < 8 and then Colour not in 0 | 3)
           or else (Depth = 16 and then Colour = 3)
         then
            return False;
         end if;
         Whole := (Width, Height, Bits => Numbers * Depth);
         Result := (if Odd then (Height, Width, Whole.Bits) else Whole);
         for Part of Order loop
            if Taken (Width, Part.Left, Part.Across) > 0 and then Taken (Height, Part.Top, Part.Down) > 0 then
               Unpacked := Unpacked + Size_Of
                 ((Taken (Width, Part.Left, Part.Across), Taken (Height, Part.Top, Part.Down), Whole.Bits));
            end if;
         end loop;
         if Long_Long_Integer'Max (Unpacked, Size_Of (Result)) > Max_Unpacked or else not Gathered then
            Release;
            return False;
         end if;
         Unpacked_Rows := new Stream_Element_Array (1 .. Stream_Element_Offset (Unpacked));
         declare
            Last : Stream_Element_Offset;
            Ok   : Boolean;
         begin
            Imagelib.Unpacking.Inflate (Packed.all, Unpacked_Rows.all, Last, Ok);
            Free (Packed);
            if not Ok or else Last /= Unpacked_Rows'Last then
               Release;
               return False;
            end if;
         end;
         Rows := new Zlib.Byte_Array (0 .. Natural (Unpacked) - 1);
         for Index in Rows'Range loop
            Rows (Index) := Zlib.Byte (Unpacked_Rows (Stream_Element_Offset (Index) + 1));
         end loop;
         Free (Unpacked_Rows);

         Turned_Rows := new Zlib.Byte_Array (0 .. Natural (Size_Of (Result)) - 1);
         Turned_Rows.all := [others => 0];
         At_Row := Rows'First;
         for Part of Order loop
            if Taken (Width, Part.Left, Part.Across) > 0 and then Taken (Height, Part.Top, Part.Down) > 0 then
               declare
                  Lay : constant Layout :=
                    (Taken (Width, Part.Left, Part.Across), Taken (Height, Part.Top, Part.Down), Whole.Bits);
               begin
                  if not Unfiltered (Rows.all, At_Row, Lay) then
                     Release;
                     return False;
                  end if;
                  for Row in 0 .. Lay.Height - 1 loop
                     declare
                        Y : constant Natural := Part.Top + Row * Part.Down;

                        --  Where the pixel at X of this row goes.
                        function To_X (X : Natural) return Natural is
                          (case Turns is when 1 => Height - 1 - Y, when 2 => Width - 1 - X, when 3 => Y);
                        function To_Y (X : Natural) return Natural is
                          (case Turns is when 1 => X, when 2 => Height - 1 - Y, when 3 => Width - 1 - X);

                        Stride : constant Positive := Row_Bytes (Result) + 1;
                        Size   : constant Natural := Whole.Bits / 8;
                     begin
                        if Size > 0 then
                           Copy_Span
                             (Rows.all, At_Row + Row * (Row_Bytes (Lay) + 1) + 1, Turned_Rows.all,
                              To    => To_Y (Part.Left) * Stride + 1 + To_X (Part.Left) * Size,
                              Count => Lay.Width,
                              Apart =>
                                Part.Across * (case Turns is when 1 => Stride, when 2 => -Size, when 3 => -Stride),
                              Size  => Size);
                        else
                           for Column in 0 .. Lay.Width - 1 loop
                              Copy_Pixel
                                (Rows.all, At_Row, Lay, Column, Row, Turned_Rows.all, Result,
                                 To_X => To_X (Part.Left + Column * Part.Across),
                                 To_Y => To_Y (Part.Left + Column * Part.Across));
                           end loop;
                        end if;
                     end;
                  end loop;
                  At_Row := At_Row + Natural (Size_Of (Lay));
               end;
            end if;
         end loop;
         Free (Rows);

         --  Pixels of a palette, or smaller than a byte, pack best as they are.
         if Colour /= 3 and then Whole.Bits >= 8 then
            Rows := new Zlib.Byte_Array (Turned_Rows'Range);
            Filter (Turned_Rows.all, Rows.all, Result);
            Free (Turned_Rows);
            Turned_Rows := Rows;
            Rows := null;
         end if;
         Pack (Turned_Rows.all, Packed, Status);
         Free (Turned_Rows);
         if Status /= Zlib.Ok then
            Release;
            return False;
         end if;

         --  Every chunk in its place: the header and the picture new, the
         --  pixels' shape turned with them, the rest as it is.
         Put (PNG_Magic);
         declare
            At_Chunk : Stream_Element_Offset := First_Chunk;
            Written  : Boolean := False;
            Ended    : Boolean := False;
         begin
            while not Ended loop
               declare
                  Item : constant Chunk := Chunk_At (At_Chunk);
                  From : constant Stream_Element_Offset := Item.First + 8;
               begin
                  if At_Chunk = First_Chunk then
                     Put_Chunk
                       ("IHDR",
                        Big_Endian (Interfaces.Unsigned_32 (Result.Width))
                        & Big_Endian (Interfaces.Unsigned_32 (Result.Height))
                        & Data (From + 8 .. From + 11) & [0]);
                  elsif Is_Named (Item, "IDAT") then
                     if not Written then
                        Written := True;
                        Put_Chunk ("IDAT", Packed.all);
                     end if;
                  elsif Odd and then Is_Named (Item, "pHYs") and then Item.Last - Item.First + 1 = 21 then
                     Put_Chunk
                       ("pHYs", Data (From + 4 .. From + 7) & Data (From .. From + 3) & Data (From + 8 .. From + 8));
                  else
                     Put (Data (Item.First .. Item.Last));
                  end if;
                  Ended := Is_Named (Item, "IEND");
                  At_Chunk := Item.Last + 1;
               end;
            end loop;
         end;
         Release;
         return True;
      end;
   exception
      when others =>
         Release;
         raise;
   end Turn;

end Files.Images.Turning.PNG;
