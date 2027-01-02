with Ada.Streams;
with Ada.Unchecked_Deallocation;

separate (Files.Text_Extraction.Unpacking.Read)
procedure Unpack
  (Data  : Bytes;
   First : Natural;
   Kind  : Stream_Kind;
   Into  : in out Gatherer;
   Past  : out Natural;
   Whole : out Boolean)
is
   --  The next byte a decoder is given.
   Next    : Natural := First;
   Decoded : Interfaces.Unsigned_64;
   Status  : Zlib.Status_Code := Zlib.Invalid_Header;

   procedure Give (Buffer : out Bytes; Count : out Natural) is
   begin
      Buffer := [others => 0];
      Count := Natural'Min (Buffer'Length, Data'Last - Next + 1);
      if Count > 0 then
         Buffer (Buffer'First .. Buffer'First + Count - 1) := Data (Next .. Next + Count - 1);
         Next := Next + Count;
      end if;
   end Give;

   procedure Receive (Piece : Bytes; Continue : in out Boolean) is
   begin
      Take (Into, Piece, Continue);
   end Receive;

   procedure Inflate (Header : Zlib.Header_Type) is
      use Ada.Streams;
      Filter   : Zlib.Filter_Type;
      --  In the heap: what is packed in what is packed is read while this is.
      type Buffers is record
         Input  : Stream_Element_Array (1 .. 32_768);
         Output : Stream_Element_Array (1 .. 65_536);
         Piece  : Bytes (1 .. 65_536);
      end record;
      type Buffers_Access is access Buffers;
      procedure Free is new Ada.Unchecked_Deallocation (Buffers, Buffers_Access);
      Work     : Buffers_Access := new Buffers;
      Input    : Stream_Element_Array renames Work.Input;
      Output   : Stream_Element_Array renames Work.Output;
      Given    : Stream_Element_Offset;
      In_Last  : Stream_Element_Offset;
      Out_Last : Stream_Element_Offset;
      Continue : Boolean := True;
   begin
      Zlib.Inflate_Init (Filter, Header, Zlib.Single_Member);
      while Continue and then not Zlib.Stream_End (Filter) loop
         Given := Stream_Element_Offset (Natural'Min (Input'Length, Data'Last - Next + 1));
         for Index in 1 .. Given loop
            Input (Index) := Stream_Element (Data (Next + Natural (Index) - 1));
         end loop;
         Zlib.Translate
           (Filter, Input (1 .. Given), In_Last, Output, Out_Last,
            (if Given = 0 then Zlib.Finish else Zlib.No_Flush));
         Next := Next + Natural (In_Last);
         if Out_Last >= Output'First then
            for Index in 1 .. Natural (Out_Last) loop
               Work.Piece (Index) := Zlib.Byte (Output (Stream_Element_Offset (Index)));
            end loop;
            Take (Into, Work.Piece (1 .. Natural (Out_Last)), Continue);
         end if;
         exit when In_Last < 1 and then Out_Last < Output'First;
      end loop;
      if Zlib.Stream_End (Filter) then
         Status := Zlib.Ok;
      end if;
      Zlib.Close (Filter, Ignore_Error => True);
      Free (Work);
   exception
      --  What came before the fault is kept.
      when Zlib.Zlib_Error =>
         Zlib.Close (Filter, Ignore_Error => True);
         Free (Work);
      when others =>
         Free (Work);
         raise;
   end Inflate;

   --  Unix compress: LZW with codes of 9 to 16 bits, least bit first.
   procedure Expand is
      Most_Bits : constant Natural := Natural (Data (First + 2) and 16#1F#);
      Blocks    : constant Boolean := (Data (First + 2) and 16#80#) /= 0;
      type Codes is array (256 .. 65_535) of Natural;
      type Ends is array (256 .. 65_535) of Zlib.Byte;
      --  In the heap, as Inflate's buffers are.
      type Tables is record
         Prefix : Codes := [others => 0];
         Suffix : Ends := [others => 0];
         Stack  : Bytes (1 .. 65_536);
      end record;
      type Tables_Access is access Tables;
      procedure Free is new Ada.Unchecked_Deallocation (Tables, Tables_Access);
      Work      : Tables_Access := new Tables;
      Prefix    : Codes renames Work.Prefix;
      Suffix    : Ends renames Work.Suffix;
      Stack     : Bytes renames Work.Stack;
      Bit       : Long_Long_Integer := 0;
      From      : constant Natural := First + 3;
      Bits      : Natural := 9;
      Free_Code : Natural := (if Blocks then 257 else 256);
      Old       : Integer := -1;
      Last_Byte : Zlib.Byte := 0;
      Code, Each, Depth : Natural;
      Continue  : Boolean := True;
      --  Codes come in groups of eight; a change of their width ends one.
      Group     : Long_Long_Integer := 0;

      procedure Change_Bits (To : Natural) is
         Wide : constant Long_Long_Integer := 8 * Long_Long_Integer (Bits);
      begin
         Group := Group + (Bit - Group + Wide - 1) / Wide * Wide;
         Bit := Group;
         Bits := To;
      end Change_Bits;
   begin
      if Most_Bits not in 9 .. 16 then
         Free (Work);
         return;
      end if;
      while Continue loop
         if Free_Code > 2 ** Bits - 1 and then Bits < Most_Bits then
            Change_Bits (Bits + 1);
         end if;
         exit when From + Natural ((Bit + Long_Long_Integer (Bits) + 7) / 8) - 1 > Data'Last;
         Code := 0;
         for Place in 0 .. Bits - 1 loop
            declare
               At_Bit : constant Long_Long_Integer := Bit + Long_Long_Integer (Place);
            begin
               if (Data (From + Natural (At_Bit / 8)) and 2 ** Natural (At_Bit mod 8)) /= 0 then
                  Code := Code + 2 ** Place;
               end if;
            end;
         end loop;
         Bit := Bit + Long_Long_Integer (Bits);
         Next := From + Natural ((Bit + 7) / 8);
         if Blocks and then Code = 256 then
            Change_Bits (9);
            Free_Code := 257;
            Old := -1;
         elsif Old < 0 then
            exit when Code > 255;
            Last_Byte := Zlib.Byte (Code);
            Old := Code;
            Take (Into, [1 => Last_Byte], Continue);
         else
            exit when Code > Free_Code;
            Depth := 0;
            Each := Code;
            if Code = Free_Code then
               Depth := 1;
               Stack (Stack'Last) := Last_Byte;
               Each := Old;
            end if;
            while Each > 255 loop
               Stack (Stack'Last - Depth) := Suffix (Each);
               Depth := Depth + 1;
               Each := Prefix (Each);
            end loop;
            Last_Byte := Zlib.Byte (Each);
            Stack (Stack'Last - Depth) := Last_Byte;
            Take (Into, Stack (Stack'Last - Depth .. Stack'Last), Continue);
            if Free_Code < 2 ** Most_Bits then
               Prefix (Free_Code) := Old;
               Suffix (Free_Code) := Last_Byte;
               Free_Code := Free_Code + 1;
            end if;
            Old := Code;
         end if;
      end loop;
      Status := Zlib.Ok;
      Free (Work);
   exception
      when others =>
         Free (Work);
         raise;
   end Expand;
begin
   case Kind is
      when Gzip        => Inflate (Zlib.GZip);
      when Zlib_Stream => Inflate (Zlib.Zlib_Header);
      when Raw_Deflate => Inflate (Zlib.Raw_Deflate);
      when Bzip2       =>
         Zlib.BZip2_Decompress_Stream (Give'Access, Receive'Access, Natural'Last, Decoded, Status);
      when Xz          =>
         Zlib.XZ_Decompress_Stream (Give'Access, Receive'Access, Natural'Last, Decoded, Status);
      when Zstandard   =>
         Zlib.Zstd_Decompress_Stream (Give'Access, Receive'Access, Max_Window_Bytes => 2 ** 27);
         Status := Zlib.Ok;
      when Lz4         =>
         Zlib.LZ4_Decompress_Stream (Give'Access, Receive'Access, Natural'Last, Decoded, Status);
      when Lzma        =>
         Zlib.LZMA_Alone_Decompress_Stream (Give'Access, Receive'Access, Natural'Last, Decoded, Status);
      when Compress    => Expand;
   end case;
   Whole := Status = Zlib.Ok;
   Past := Next;
exception
   when Error : Zlib.Zlib_Error | Constraint_Error | Storage_Error =>
      Files.Diagnostics.Note (Error, "Files.Text_Extraction");
      Whole := False;
      Past := Next;
end Unpack;
