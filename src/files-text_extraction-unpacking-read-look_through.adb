separate (Files.Text_Extraction.Unpacking.Read)
procedure Look_Through (Data : in out Bytes; Depth : Natural) is
   Index : Natural := Data'First;

   function Starts (Sign : String; At_Index : Integer) return Boolean is
     (At_Index >= Data'First and then At_Index + Sign'Length - 1 <= Data'Last
      and then (for all Place in Sign'Range =>
                  Data (At_Index + Place - Sign'First) = Character'Pos (Sign (Place))));

   function Two (At_Index : Natural) return Natural is
     (Natural (Data (At_Index)) + 256 * Natural (Data (At_Index + 1)));

   type Archive_Kind is (Seven_Zip, Rar, Cabinet, Disc, Zip);

   Gzip_Sign      : constant String := Character'Val (16#1F#) & Character'Val (16#8B#) & Character'Val (8);
   Compress_Sign  : constant String := Character'Val (16#1F#) & Character'Val (16#9D#);
   Xz_Sign        : constant String := Character'Val (16#FD#) & "7zXZ" & ASCII.NUL;
   Zstandard_Sign : constant String := Character'Val (16#28#) & Character'Val (16#B5#) & "/" & Character'Val (16#FD#);
   Lz4_Sign       : constant String :=
     Character'Val (4) & Character'Val (16#22#) & Character'Val (16#4D#) & Character'Val (16#18#);
   Seven_Zip_Sign : constant String :=
     "7z" & Character'Val (16#BC#) & Character'Val (16#AF#) & Character'Val (16#27#) & Character'Val (16#1C#);
   Rar_Sign       : constant String := "Rar!" & Character'Val (16#1A#) & Character'Val (7);
   Cab_Sign       : constant String := "MSCF" & ASCII.NUL & ASCII.NUL & ASCII.NUL & ASCII.NUL;
   Member_Sign    : constant String := "PK" & Character'Val (3) & Character'Val (4);
   Lzma_Sign      : constant String := "]" & ASCII.NUL & ASCII.NUL;

   --  The bytes of a stream are no text themselves.
   procedure Blank (First : Natural; Past : Natural) is
   begin
      for Place in First .. Natural'Min (Past - 1, Data'Last) loop
         Data (Place) := 0;
      end loop;
   end Blank;

   --  A picture's pixels or, its pages read already, a page's description.
   function Is_No_Text (First : Natural) return Boolean is
      From : constant Natural := Integer'Max (Data'First, First - 400);
   begin
      if Starts ("IDAT", First - 4) then
         return True;
      end if;
      for Place in reverse From .. First - 1 loop
         exit when Starts ("endobj", Place);
         if Starts ("/Image", Place) then
            return True;
         end if;
      end loop;
      return False;
   end Is_No_Text;

   --  Unpack a stream and look through what it holds.
   procedure Follow (Begins, First : Natural; Kind : Stream_Kind; Done : out Boolean) is
      Into  : Gatherer;
      Past  : Natural;
      Whole : Boolean;

      function Is_Page_Code return Boolean is
         Head : String (1 .. Natural'Min (Into.Used, 20_000));
      begin
         for Place in Head'Range loop
            Head (Place) := Character'Val (Into.Held (Place));
         end loop;
         return Ada.Strings.Fixed.Index (Head, " Tf") > 0
           and then (Ada.Strings.Fixed.Index (Head, "Tj") > 0 or else Ada.Strings.Fixed.Index (Head, "TJ") > 0);
      end Is_Page_Code;
   begin
      Into.Depth := Depth;
      Unpack (Data, First, Kind, Into, Past, Whole);
      Done := (if Whole then Into.Total > 0 else Into.Total >= Least_Unpacked);
      if Done then
         if Is_No_Text (First) or else (Skip_Page_Code and then Into.Used > 0 and then Is_Page_Code) then
            Into.Used := 0;
         end if;
         Look (Into);
         Blank (Begins, Past);
         Index := Natural'Max (Index + 1, Past);
      end if;
      Free (Into.Held);
   exception
      when others =>
         Free (Into.Held);
         raise;
   end Follow;

   function Eight (At_Index : Natural; Bytes : Positive := 8) return Long_Long_Integer is
      Value : Long_Long_Integer := 0;
   begin
      for Place in reverse 0 .. Bytes - 1 loop
         exit when At_Index + Place > Data'Last or else Value > 2 ** 52;
         Value := Value * 256 + Long_Long_Integer (Data (At_Index + Place));
      end loop;
      return Value;
   end Eight;

   --  The first byte after the archive at Begins, by what its format says of
   --  its length; the end of the data where that is not found.
   function Past_Archive (Begins : Natural; Kind : Archive_Kind) return Natural is
      Length : Long_Long_Integer := Long_Long_Integer'Last;

      procedure Find_End (Sign : String; More : Natural) is
      begin
         for Place in Begins .. Data'Last - Sign'Length + 1 loop
            if Data (Place) = Character'Pos (Sign (Sign'First)) and then Starts (Sign, Place) then
               Length := Long_Long_Integer (Place - Begins + Sign'Length + More);
               return;
            end if;
         end loop;
      end Find_End;
   begin
      case Kind is
         when Seven_Zip => Length := 32 + Eight (Begins + 12) + Eight (Begins + 20);
         when Cabinet   => Length := Eight (Begins + 8, Bytes => 4);
         when Disc      => Length := 2_048 * Eight (Begins + 16#8050#, Bytes => 4);
         when Zip       => Find_End ("PK" & Character'Val (5) & Character'Val (6), 18);
         when Rar       =>
            Find_End
              (Character'Val (16#1D#) & "wVQ" & Character'Val (3) & Character'Val (5) & Character'Val (4) & ASCII.NUL,
               0);
            if Length = Long_Long_Integer'Last then
               Find_End
                 (Character'Val (16#C4#) & "={" & ASCII.NUL & "@" & Character'Val (7) & ASCII.NUL, 0);
            end if;
      end case;
      return
        (if Length <= 0 or else Length > Long_Long_Integer (Data'Last - Begins + 1) then Data'Last + 1
         else Begins + Natural (Length));
   end Past_Archive;

   --  The archive is unpacked by the library, and then no text itself.
   procedure Follow_Archive (Begins : Natural; Kind : Archive_Kind; Done : out Boolean) is
      Past : constant Natural := Past_Archive (Begins, Kind);
   begin
      Open_Archive (Data (Begins .. Past - 1), Depth, Done);
      if Done then
         Blank (Begins, Past);
         Index := Past;
      end if;
   end Follow_Archive;

   --  ZIP members are unpacked one by one, as the archive need not be whole;
   --  but for the methods only the library reads, all of it is, before
   --  anything of it is blanked.
   function Has_Rare_Member (Begins : Natural) return Boolean is
      Past : constant Natural := Past_Archive (Begins, Zip);
   begin
      for Place in Begins .. Past - 30 loop
         if Data (Place) = Character'Pos ('P') and then Starts (Member_Sign, Place)
           and then Two (Place + 8) in 1 .. 7 | 9 .. 10 | 14 | 95 | 98
         then
            return True;
         end if;
      end loop;
      return False;
   end Has_Rare_Member;

   --  Up to where that was asked.
   Asked_To : Natural := 0;

   --  A ZIP member, by the header before it: it need not be in an archive
   --  that is whole.
   procedure Follow_Member (Done : out Boolean) is
      First : Natural;
   begin
      Done := False;
      if Index + 30 > Data'Last then
         return;
      elsif Index >= Asked_To then
         Asked_To := Past_Archive (Index, Zip);
         if Has_Rare_Member (Index) then
            Follow_Archive (Index, Zip, Done);
            if Done then
               return;
            end if;
         end if;
      end if;
      First := Index + 30 + Two (Index + 26) + Two (Index + 28);
      if First > Data'Last then
         return;
      elsif (Two (Index + 6) mod 2) = 1 then
         Missed.Enciphered := True;
         declare
            Size : constant Long_Long_Integer :=
              Long_Long_Integer (Two (Index + 18)) + 65_536 * Long_Long_Integer (Two (Index + 20));
         begin
            if Size > 0 and then Size <= Long_Long_Integer (Data'Last - First + 1) then
               Blank (First, First + Natural (Size));
            end if;
         end;
      elsif Two (Index + 8) = 8 then
         --  Its name is a file's in the archive, and stays.
         Follow (First, First, Raw_Deflate, Done);
      end if;
   end Follow_Member;

   procedure Find_Text is
      Text : String (1 .. Data'Length) with Import, Address => Data'Address;
   begin
      Find (Tables, Text, Put);
   end Find_Text;

   Done : Boolean;
begin
   if Depth <= Most_Deep then
      if Starts ("CD001", Data'First + 16#8001#) then
         Follow_Archive (Data'First, Disc, Done);
      end if;
      if Index = Data'First and then Starts (Lzma_Sign, Index) then
         Follow (Index, Index, Lzma, Done);
      end if;
      while Index < Data'Last loop
         exit when (Index mod 65_536) = 0 and then Stops;
         Done := False;
         case Data (Index) is
            when 16#1F# =>
               if Starts (Gzip_Sign, Index) then
                  Follow (Index, Index, Gzip, Done);
               elsif Starts (Compress_Sign, Index) and then Index + 4 < Data'Last
                 and then (Data (Index + 2) and 16#60#) = 0
               then
                  Follow (Index, Index, Compress, Done);
               end if;
            when 16#78# =>
               if Data (Index + 1) in 16#01# | 16#5E# | 16#9C# | 16#DA# then
                  Follow (Index, Index, Zlib_Stream, Done);
               end if;
            when Character'Pos ('B') =>
               if Starts ("BZh", Index) and then Index + 9 < Data'Last and then Starts ("1AY&SY", Index + 4) then
                  Follow (Index, Index, Bzip2, Done);
               end if;
            when 16#FD# =>
               if Starts (Xz_Sign, Index) then
                  Follow (Index, Index, Xz, Done);
               end if;
            when 16#28# =>
               if Starts (Zstandard_Sign, Index) then
                  Follow (Index, Index, Zstandard, Done);
               end if;
            when 4 =>
               if Starts (Lz4_Sign, Index) then
                  Follow (Index, Index, Lz4, Done);
               end if;
            when Character'Pos ('P') =>
               if Starts (Member_Sign, Index) then
                  Follow_Member (Done);
               end if;
            when Character'Pos ('7') =>
               if Starts (Seven_Zip_Sign, Index) then
                  Follow_Archive (Index, Seven_Zip, Done);
               end if;
            when Character'Pos ('R') =>
               if Starts (Rar_Sign, Index) then
                  Follow_Archive (Index, Rar, Done);
               end if;
            when Character'Pos ('M') =>
               if Starts (Cab_Sign, Index) then
                  Follow_Archive (Index, Cabinet, Done);
               end if;
            when others =>
               null;
         end case;
         if not Done then
            Index := Index + 1;
         end if;
      end loop;
   end if;
   if Go_On.all then
      Find_Text;
   end if;
end Look_Through;
