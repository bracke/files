separate (Files.File_System.Embedded_Pictures)
function Layered_Picture (Path : String; Max_Size : Natural) return Files.Images.Decoded_Image is
   use Byte_Reader;
   use type Ada.Streams.Stream_Element;
   use type Ada.Streams.Stream_Element_Offset;

   File     : Reader;
   Is_Large : Boolean := False;

   function U16 (Offset : Long_Long_Integer) return Long_Long_Integer is (Number (File, Offset, 2, True));
   function U32 (Offset : Long_Long_Integer) return Long_Long_Integer is (Number (File, Offset, 4, True));

   --  The small JPEG among the image resources.
   function Thumbnail (Start, Length : Long_Long_Integer) return Files.Images.Decoded_Image is
      Position : Long_Long_Integer := Start;
      Id, Size : Long_Long_Integer;
   begin
      while Position + 12 <= Start + Length and then Text (Bytes (File, Position, 4)) = "8BIM" loop
         Id := U16 (Position + 4);
         --  A name, its length before it, filled up to an even count.
         Position := Position + 6 + (Number (File, Position + 6, 1, True) + 2) / 2 * 2;
         Size := U32 (Position);
         Position := Position + 4;
         if Id = 1036 and then Size in 29 .. 4 * 1024 * 1024 then
            return Files.Images.Decode_Image_Data (Bytes (File, Position + 28, Natural (Size - 28)), Max_Size);
         end if;
         Position := Position + (Size + 1) / 2 * 2;
      end loop;
      return (others => <>);
   end Thumbnail;

   --  The finished picture at the file's end: its channels one after the
   --  other, each row as it is or packed (PackBits). Taken at every Step-th
   --  pixel, twice as fine as it is wanted, and scaled smoothly from there.
   function Finished
     (Start         : Long_Long_Integer;
      Width, Height : Positive;
      Channels      : Positive;
      Mode          : Long_Long_Integer)
      return Files.Images.Decoded_Image
   is
      Packed      : constant Boolean := U16 (Start) = 1;
      Count_Width : constant Positive := (if Is_Large then 4 else 2);
      Longest     : constant Positive := Positive'Max (Width, Height);
      Step        : constant Positive := (if Max_Size = 0 then 1 else Positive'Max (1, Longest / (2 * Max_Size)));
      Cols        : constant Positive := (Width + Step - 1) / Step;
      Rows        : constant Positive := (Height + Step - 1) / Step;
      Colours     : constant Positive := (case Mode is when 3 => 3, when 4 => 4, when others => 1);
      Rows_Start  : constant Long_Long_Integer :=
        Start + 2
        + (if Packed then Long_Long_Integer (Height) * Long_Long_Integer (Channels) * Long_Long_Integer (Count_Width)
           else 0);

      type Sample_Array is array (Natural range <>) of Interfaces.Unsigned_8;
      type Sample_Access is access Sample_Array;
      procedure Free is new Ada.Unchecked_Deallocation (Sample_Array, Sample_Access);
      Samples  : Sample_Access := new Sample_Array'(0 .. Cols * Rows * Colours - 1 => 0);
      Position : Long_Long_Integer := Rows_Start;

      --  Keep the samples of the row stored in Data.
      procedure Keep (Channel, Row : Natural; Data : Byte_Array) is
         Column : Natural := 0;

         procedure Put (Value : Ada.Streams.Stream_Element) is
         begin
            if Column < Width and then Column mod Step = 0 then
               Samples ((Row / Step * Cols + Column / Step) * Colours + Channel) := Interfaces.Unsigned_8 (Value);
            end if;
            Column := Column + 1;
         end Put;

         Index : Ada.Streams.Stream_Element_Offset := Data'First;
         Run   : Ada.Streams.Stream_Element_Offset;
      begin
         if not Packed then
            for Value of Data loop
               Put (Value);
            end loop;
            return;
         end if;
         while Index <= Data'Last and then Column < Width loop
            if Data (Index) < 128 then
               Run := Ada.Streams.Stream_Element_Offset (Data (Index)) + 1;
               for Next in Index + 1 .. Ada.Streams.Stream_Element_Offset'Min (Index + Run, Data'Last) loop
                  Put (Data (Next));
               end loop;
               Index := Index + Run + 1;
            elsif Data (Index) = 128 then
               Index := Index + 1;
            else
               if Index < Data'Last then
                  for Times in 1 .. 257 - Natural (Data (Index)) loop
                     Put (Data (Index + 1));
                  end loop;
               end if;
               Index := Index + 2;
            end if;
         end loop;
      end Keep;

      --  The samples as pixels.
      function Coloured return Files.Images.Decoded_Image is
         Result   : Files.Images.Decoded_Image;
         At_Pixel : Natural := 0;

         function Sample (Channel : Natural) return Interfaces.Unsigned_8 is
           (Samples (At_Pixel * Colours + Natural'Min (Channel, Colours - 1)));
      begin
         Result.Pixels.Set_Length (Ada.Containers.Count_Type (Cols * Rows * 4));
         for Pixel in 0 .. Cols * Rows - 1 loop
            At_Pixel := Pixel;
            for Channel in 0 .. 2 loop
               --  Inks are kept inverted: 255 is none.
               Result.Pixels.Replace_Element
                 (Result.Pixels.First_Index + Pixel * 4 + Channel,
                  (if Mode = 4
                   then Interfaces.Unsigned_8 (Natural (Sample (Channel)) * Natural (Sample (3)) / 255)
                   else Sample (Channel)));
            end loop;
            Result.Pixels.Replace_Element (Result.Pixels.First_Index + Pixel * 4 + 3, 255);
         end loop;
         Result.Width := Cols;
         Result.Height := Rows;
         Result.Source_Width := Width;
         Result.Source_Height := Height;
         Result.Available := True;
         Fit (Result, Max_Size);
         return Result;
      end Coloured;

      Length : Long_Long_Integer;
   begin
      for Channel in 0 .. Colours - 1 loop
         for Row in 0 .. Height - 1 loop
            Length :=
              (if Packed
               then Number (File, Start + 2 + Long_Long_Integer (Channel * Height + Row)
                                  * Long_Long_Integer (Count_Width), Count_Width, True)
               else Long_Long_Integer (Width));
            --  A file cut short is no picture, rather than one black from there on.
            if Length > File.Size - Position then
               raise Ada.IO_Exceptions.End_Error;
            end if;
            if Row mod Step = 0 then
               Keep (Channel, Row, Bytes (File, Position, Natural (Length)));
            end if;
            Position := Position + Length;
         end loop;
      end loop;
      return Result : constant Files.Images.Decoded_Image := Coloured do
         Free (Samples);
      end return;
   exception
      when others =>
         Free (Samples);
         raise;
   end Finished;

   Width, Height, Channels, Mode, Resources, Layers, Data : Long_Long_Integer;
begin
   Open (File, Path);
   if Text (Bytes (File, 0, 4)) /= "8BPS" then
      return (others => <>);
   end if;
   Is_Large := U16 (4) = 2;
   Channels := U16 (12);
   Height := U32 (14);
   Width := U32 (18);
   Mode := U16 (24);
   Resources := 26 + 4 + U32 (26);
   Layers := Resources + 4 + U32 (Resources);
   Data := Layers + (if Is_Large then 8 + Number (File, Layers, 8, True) else 4 + U32 (Layers));
   if U16 (22) = 8 and then U16 (Data) in 0 .. 1
     and then (Mode = 1 or else (Mode = 3 and then Channels >= 3) or else (Mode = 4 and then Channels >= 4))
     and then Width in 1 .. Files.Images.Max_File_Source_Side and then Height in 1 .. Files.Images.Max_File_Source_Side
     and then Width * Height <= Files.Images.Max_File_Source_Pixels
     and then Data + 2 < File.Size
   then
      return Finished (Data, Positive (Width), Positive (Height), Positive (Channels), Mode);
   end if;
   return Thumbnail (Resources + 4, U32 (Resources));
end Layered_Picture;
