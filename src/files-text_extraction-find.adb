separate (Files.Text_Extraction)
procedure Find
  (Tables : Character_Tables;
   Data   : String;
   Put    : not null access procedure (Text : String))
is
   T : Table_Data renames Tables.Data.all;

   --  Compressed or enciphered bytes are any text's by chance: in a block as
   --  even as those a piece has to be longer.
   Block         : constant := 4_096;
   Least_By_Luck : constant := 8;

   --  What a passage must score for a set of its own, more than chance does.
   Least_Own_Score : constant := 12;

   --  The bytes looked at to tell the character set.
   Most_Judged : constant := 2_000_000;

   type Block_Flags is array (Natural range <>) of Boolean with Pack;
   type Flags_Access is access Block_Flags;
   Even_Blocks : constant Flags_Access := new Block_Flags'(0 .. Data'Length / Block => False);

   type Wide_Form is (Utf16_Little, Utf16_Big, Utf32_Little, Utf32_Big);

   type Wide_Run is record
      First : Positive;
      Last  : Natural;
      Form  : Wide_Form;
   end record;

   package Run_Vectors is new Ada.Containers.Vectors (Positive, Wide_Run);
   Wide_Runs : Run_Vectors.Vector;

   --  Sets counted from 1: the single-byte ones, the double-byte ones, then
   --  EBCDIC. No_Set: none fits.
   Ebcdic_Set : constant := Single_Sets + Double_Sets + 1;
   No_Set     : constant := 0;
   subtype Set_Number is Natural range No_Set .. Ebcdic_Set;
   subtype Known_Set is Set_Number range 1 .. Ebcdic_Set;
   Chosen : Set_Number := No_Set;

   function Is_Even (Index : Positive) return Boolean is (Even_Blocks ((Index - Data'First) / Block));

   function Byte (Index : Positive) return Unit is (Character'Pos (Data (Index)));

   --  A byte of text in ASCII and what builds on it.
   function Is_Text_Byte (Char : Character) return Boolean is
     (Char in ' ' .. '~' | ASCII.HT | ASCII.LF | ASCII.CR or else Character'Pos (Char) >= 128);

   function Is_Letter (Class : Character_Class) return Boolean is
     (Class in Upper | Lower | Letter | Ideograph | Rare_Ideograph);

   function Class_Of (Code : Natural) return Character_Class is
     (if Code <= 16#FFFF# then T.Class (Unit (Code))
      elsif Code in 16#1F000# .. 16#1FAFF# then Sign
      elsif Code in 16#20000# .. 16#3FFFF# then Rare_Ideograph
      elsif Code in 16#10000# .. 16#1EFFF# then Letter
      else Nothing);

   ----------------
   -- One piece  --
   ----------------

   --  The piece being put together.
   Piece     : Unbounded_String;
   Total     : Natural := 0;
   Inked     : Natural := 0;
   Lettered  : Natural := 0;
   After_CR  : Boolean := False;

   procedure Start_Piece is
   begin
      Piece := Null_Unbounded_String;
      Total := 0;
      Inked := 0;
      Lettered := 0;
      After_CR := False;
   end Start_Piece;

   procedure Add (Code : Natural) is
      Class : constant Character_Class := Class_Of (Code);
   begin
      if Code = 10 and then After_CR then
         After_CR := False;
         return;
      end if;
      After_CR := Code = 13;
      Append (Piece, (if Code = 13 then [1 => ASCII.LF] else Guikit.Utf8.Encode (Code)));
      Total := Total + 1;
      if Class /= White then
         Inked := Inked + 1;
         if Is_Letter (Class) or else Class in Digit | Mark then
            Lettered := Lettered + 1;
         end if;
      end if;
   end Add;

   procedure End_Piece (Least : Positive := Least_Characters) is
      Text        : constant String := To_String (Piece);
      First       : Natural := Text'First;
      Last        : Natural := Text'Last;
   begin
      --  Mostly letters or digits; of a short piece, two in three.
      if Total >= Least and then Lettered >= 3
        and then (if Inked < 16 then Lettered * 3 >= Inked * 2 else Lettered * 2 >= Inked)
      then
         while First <= Last and then Text (First) in ASCII.LF | ' ' | ASCII.HT loop
            First := First + 1;
         end loop;
         --  The first line keeps its indent.
         while First > Text'First and then Text (First - 1) in ' ' | ASCII.HT loop
            First := First - 1;
         end loop;
         while Last >= First and then Text (Last) in ASCII.LF | ' ' | ASCII.HT loop
            Last := Last - 1;
         end loop;
         Put (Text (First .. Last));
      end if;
      Start_Piece;
   end End_Piece;

   ----------------------
   -- Two- and four-byte --
   ----------------------

   function Width (Form : Wide_Form) return Positive is (if Form in Utf16_Little | Utf16_Big then 2 else 4);

   --  The code unit at Index; 0 for a UTF-32 one that is no character.
   function Unit_At (Index : Positive; Form : Wide_Form) return Natural is
     (case Form is
         when Utf16_Little => Natural (Byte (Index)) + 256 * Natural (Byte (Index + 1)),
         when Utf16_Big    => 256 * Natural (Byte (Index)) + Natural (Byte (Index + 1)),
         when Utf32_Little =>
           (if Byte (Index + 3) /= 0 or else Byte (Index + 2) > 16#10# then 0
            else Natural (Byte (Index)) + 256 * Natural (Byte (Index + 1)) + 65_536 * Natural (Byte (Index + 2))),
         when Utf32_Big    =>
           (if Byte (Index) /= 0 or else Byte (Index + 1) > 16#10# then 0
            else Natural (Byte (Index + 3)) + 256 * Natural (Byte (Index + 2)) + 65_536 * Natural (Byte (Index + 1))));

   function In_Data (Index : Positive; Form : Wide_Form) return Boolean is
     (Index <= Data'Last - Width (Form) + 1);

   function Is_Pair (Index : Positive; Form : Wide_Form) return Boolean is
     (Form in Utf16_Little | Utf16_Big
      and then Index <= Data'Last - 3
      and then Unit_At (Index, Form) in 16#D83C# .. 16#D83E# | 16#D840# .. 16#D87F#
      and then Unit_At (Index + 2, Form) in 16#DC00# .. 16#DFFF#);

   --  How much of a run's other bytes is UTF-8.
   procedure Judge_Utf8 (First : Positive; Last : Natural; Good, Bad : out Natural);

   --  Whether other bytes than ASCII there are text a byte at a time: UTF-8,
   --  or a set that writes ideographs in two of them.
   function Is_Bytewise (Run : Wide_Run) return Boolean;

   --  Whether a run of units is text rather than numbers or chance: by its
   --  ASCII, by one alphabet, or by usual ideographs.
   function Reads (Run : Wide_Run; Count : Natural) return Boolean is
      Step     : constant Positive := Width (Run.Form);
      Ascii    : Natural := 0;
      Usual    : Natural := 0;
      Odd      : Natural := 0;
      Printed  : Natural := 0;
      Lowers   : Natural := 0;
      Uppers   : Natural := 0;
      Distinct : Natural := 0;
      Seen     : array (1 .. 6) of Natural := [others => 0];
      Pages    : array (0 .. 255) of Natural := [others => 0];
      Best     : Natural := 0;
      Index    : Positive := Run.First;
      Looked   : Natural := 0;
      Bounded  : constant Boolean :=
        (Run.First - Step < Data'First or else Unit_At (Run.First - Step, Run.Form) = 0)
        and then (Run.Last + Step > Data'Last or else Unit_At (Run.Last + 1, Run.Form) = 0);
      Luck     : constant Boolean := Is_Even (Run.First);
   begin
      while Index < Run.Last and then Looked < 4_000 loop
         declare
            Code  : constant Natural := Unit_At (Index, Run.Form);
            Class : constant Character_Class := Class_Of (Code);
         begin
            Looked := Looked + 1;
            if Code < 128 then
               Ascii := Ascii + 1;
            elsif Class in Ideograph | Point or else Code = 16#3000# then
               Usual := Usual + 1;
            elsif Class = Rare_Ideograph then
               Odd := Odd + 1;
            end if;
            if Code / 256 in 16#20# .. 16#7E# and then Code mod 256 in 16#20# .. 16#7E# then
               Printed := Printed + 1;
            end if;
            if Class = Lower then
               Lowers := Lowers + 1;
            elsif Class = Upper then
               Uppers := Uppers + 1;
            end if;
            if Code in 128 .. 16#FFFF# and then (Is_Letter (Class) or else Class = Mark) then
               Pages (Code / 256) := Pages (Code / 256) + 1;
            end if;
            if Distinct < Seen'Last and then not (for some Old of Seen (1 .. Distinct) => Old = Code) then
               Distinct := Distinct + 1;
               Seen (Distinct) := Code;
            end if;
         end;
         Index := Index + Step;
      end loop;
      if Distinct < 3 then
         return False;
      elsif Ascii >= 4 and then Ascii * 2 >= Looked then
         return not Luck or else Count >= Least_By_Luck;
      end if;
      if Is_Bytewise (Run) then
         return False;
      end if;
      for Page in 3 .. 16#2F# loop
         Best := Natural'Max (Best, Pages (Page));
      end loop;
      if Best >= 4 and then (Best + Ascii) * 5 >= Looked * 4 then
         return (if Uppers + Lowers > Looked / 2 then Lowers >= Uppers) and then (Count >= 6 or else Bounded);
      end if;
      return Usual * 10 >= (Looked - Ascii) * 9
        and then Printed * 10 < Looked * 7
        and then Usual >= (if Luck then 12 elsif Bounded then 4 else 6)
        and then Odd * 10 <= Looked;
   end Reads;

   --  Which script a letter is of, as far as sets mix them up.
   function Script_Of (Code : Natural) return Natural is
     (if Code < 16#250# or else Code in 16#1E00# .. 16#1EFF# then 0 else Code / 256);

   procedure Find_Wide_Runs is
      Index : Positive := Data'First;

      --  How much like text the units of a run are; read a byte off, the same
      --  letters come out but for the spaces between them.
      function Worth (Run : Wide_Run) return Integer is
         Result : Integer := 0;
         Place  : Positive := Run.First;
      begin
         while Place < Run.Last and then Place < Run.First + 4_000 loop
            declare
               Code  : constant Natural := Unit_At (Place, Run.Form);
               Class : constant Character_Class := Class_Of (Code);
            begin
               Result := Result
                 + (if Class = White then 4 elsif Code < 128 then 3
                    elsif Code <= 16#FFFF# then Integer (T.Weight (Unit (Code))) else 0)
                 - (if Class in Nothing | Sign then 4 else 0);
            end;
            Place := Place + Width (Run.Form);
         end loop;
         return Result;
      end Worth;

      --  Which letters are written together: Latin ones, those of East Asia,
      --  or those of one other page; 0 for what stands beside any.
      function Company_Of (Code : Natural) return Natural is
        (if Code < 128 or else not (Is_Letter (Class_Of (Code)) or else Code in 16#FF00# .. 16#FFEF#) then 0
         elsif Script_Of (Code) = 0 then 1
         elsif Code in 16#1100# .. 16#11FF# | 16#2E80# .. 16#D7FF# | 16#F900# .. 16#FAFF#
           | 16#FF00# .. 16#FFEF# | 16#20000# .. 16#3FFFF# then 2
         else 3 + Code / 256);

      --  Leave out what chance put before the text of a run, or behind it:
      --  letters that keep changing between scripts, up to the first words.
      procedure Trim (Run : in out Wide_Run) is
         Step : constant Positive := Width (Run.Form);

         --  How many units to leave out from one end, at most the first 64.
         function Strays (Backwards : Boolean) return Natural is
            Units   : constant Natural := Natural'Min (64, (Run.Last - Run.First + 1) / Step);
            Before  : Natural := 0;
            Changes : Natural := 0;
            Row     : Natural := 0;
         begin
            for Number in 0 .. Units - 1 loop
               declare
                  Code    : constant Natural :=
                    Unit_At ((if Backwards then Run.Last - Step + 1 - Number * Step
                              else Run.First + Number * Step), Run.Form);
                  Company : constant Natural := Company_Of (Code);
               begin
                  Row := (if Code < 128 then Row + 1 else 0);
                  if Company /= 0 then
                     if Before /= 0 and then Company /= Before then
                        Changes := Changes + 1;
                     end if;
                     Before := Company;
                  end if;
                  if Row = Least_Characters then
                     return (if Changes > 0 and then Changes * 3 >= Number - Least_Characters
                             then Number - Least_Characters + 1 else 0);
                  end if;
               end;
            end loop;
            return 0;
         end Strays;
      begin
         Run.First := Run.First + Step * Strays (Backwards => False);
         Run.Last := Run.Last - Step * Strays (Backwards => True);
      end Trim;

      function Fits (At_Index : Positive; Form : Wide_Form) return Boolean is
        (Class_Of (Unit_At (At_Index, Form)) not in Nothing | Sign or else Is_Pair (At_Index, Form));

      procedure Try (Form : Wide_Form; Done : in out Boolean) is
         Step  : constant Positive := Width (Form);
         Next  : Positive := Index;
         Count : Natural := 0;
      begin
         if Done then
            return;
         end if;
         while In_Data (Next, Form) and then Fits (Next, Form) loop
            Count := Count + 1;
            Next := Next + (if Is_Pair (Next, Form) then 4 else Step);
         end loop;
         if Count >= Least_Characters then
            declare
               Run   : Wide_Run := (Index, Next - 1, Form);
               Other : Wide_Run;
            begin
               if Reads (Run, Count) then
                  if Form in Utf16_Little | Utf16_Big then
                     for Off in 0 .. 1 loop
                        for Order in Utf16_Little .. Utf16_Big loop
                           Other := (Index + Off, Index + Off - 1, Order);
                           Next := Index + Off;
                           while In_Data (Next, Order) and then Fits (Next, Order) loop
                              Next := Next + (if Is_Pair (Next, Order) then 4 else 2);
                           end loop;
                           Other.Last := Next - 1;
                           if Other.Last - Other.First + 1 >= 2 * Least_Characters
                             and then Worth (Other) > Worth (Run)
                           then
                              Run := Other;
                           end if;
                        end loop;
                     end loop;
                     Next := Run.Last + 1;
                  end if;
                  Trim (Run);
                  Wide_Runs.Append (Run);
                  Index := Next;
                  Done := True;
               end if;
            end;
         end if;
      end Try;

      --  A run already seen not to read is not tried again from inside it.
      Barred : array (Wide_Form, 0 .. 3) of Natural := [others => [others => 0]];

      procedure Consider (Form : Wide_Form; Done : in out Boolean) is
         Phase : constant Natural := Index mod Width (Form);
         Stop  : Positive := Index;
      begin
         if Done or else Index < Barred (Form, Phase) or else not In_Data (Index, Form)
           or else not Fits (Index, Form)
         then
            return;
         end if;
         Try (Form, Done);
         if not Done then
            while In_Data (Stop, Form) and then Fits (Stop, Form) loop
               Stop := Stop + (if Is_Pair (Stop, Form) then 4 else Width (Form));
            end loop;
            --  A long one may turn into text further on.
            Barred (Form, Phase) := Natural'Min (Stop, Index + 64);
         end if;
      end Consider;
   begin
      while Index < Data'Last loop
         declare
            Done : Boolean := False;
         begin
            for Form in reverse Wide_Form loop
               Consider (Form, Done);
            end loop;
            if not Done then
               Index := Index + 1;
            end if;
         end;
      end loop;
   end Find_Wide_Runs;

   procedure Put_Wide (Run : Wide_Run) is
      Index : Positive := Run.First;
   begin
      while Index < Run.Last loop
         if Is_Pair (Index, Run.Form) then
            Add (16#10000# + (Unit_At (Index, Run.Form) - 16#D800#) * 16#400#
                 + (Unit_At (Index + 2, Run.Form) - 16#DC00#));
            Index := Index + 4;
         else
            Add (Unit_At (Index, Run.Form));
            Index := Index + Width (Run.Form);
         end if;
      end loop;
      End_Piece;
   end Put_Wide;

   function Is_Bytewise (Run : Wide_Run) return Boolean is
      High      : Natural := 0;
      Looked    : constant Natural := Natural'Min (Run.Last, Run.First + 4_000);
      Good, Bad : Natural;
   begin
      for Index in Run.First .. Looked loop
         if Character'Pos (Data (Index)) >= 128 then
            High := High + 1;
         end if;
      end loop;
      Judge_Utf8 (Run.First, Looked, Good, Bad);
      return High * 20 >= (Looked - Run.First + 1) * 19
        or else (Good >= 2 and then Good * 3 >= High and then Bad * 4 <= Good + 4);
   end Is_Bytewise;

   -------------------
   -- Runs of bytes --
   -------------------

   function Is_Double (Set : Set_Number) return Boolean is
     (Set in Single_Sets + 1 .. Single_Sets + Double_Sets);

   --  The character of the pair at Index in a double-byte set; 0 for none.
   function Pair_Code (Set : Known_Set; Index : Positive; Last : Natural) return Natural is
     (if Index < Last and then Data (Index) in T.Double'Range (2) and then Data (Index + 1) in T.Double'Range (3)
      then Natural (T.Double (Set - Single_Sets, Data (Index), Data (Index + 1)))
      else 0);

   function Single_Code (Set : Known_Set; Char : Character) return Natural is
     (if Set = Ebcdic_Set then Natural (T.Ebcdic (Char))
      elsif Character'Pos (Char) < 128 then Character'Pos (Char)
      elsif Is_Double (Set) then 0
      else Natural (T.Single (Set, Char)));

   --  A letter of Hebrew or Greek that only ends words.
   function Is_Final (Code : Natural) return Boolean is
     (Code in 16#3C2# | 16#5DA# | 16#5DD# | 16#5DF# | 16#5E3# | 16#5E5#);

   --  How well a run reads in a set: above 0 when it does, by more than
   --  chance gives it.
   function Score (Set : Known_Set; First : Positive; Last : Natural) return Integer is
      Result : Integer := 0;
      Index  : Positive := First;
      Before : Natural := 32;
      Was_High : Boolean := False;
      --  Bytes outside ASCII, and those that are letters of other scripts.
      High     : Natural := 0;
      Foreign  : Natural := 0;
   begin
      if Set = Ebcdic_Set then
         declare
            Letters : Natural := 0;
            Spaces  : Natural := 0;
         begin
            for At_Index in First .. Last loop
               declare
                  Code : constant Natural := Natural (T.Ebcdic (Data (At_Index)));
               begin
                  if Code = 32 then
                     Spaces := Spaces + 1;
                  elsif Is_Letter (Class_Of (Code)) or else Code in 48 .. 57 then
                     Letters := Letters + 1;
                  end if;
               end;
            end loop;
            return
              (if Last - First + 1 >= 8 and then Letters * 10 >= (Last - First + 1) * 6 and then Spaces > 0
               then 4 * Letters else -1);
         end;
      end if;
      while Index <= Last loop
         declare
            Char : constant Character := Data (Index);
            Code : Natural;
            Class : Character_Class;
            Next_Class : Character_Class;
         begin
            if Character'Pos (Char) < 128 then
               if Char in 'a' .. 'z' | 'A' .. 'Z' and then Was_High and then not Is_Double (Set)
                 and then Is_Letter (Class_Of (Before)) and then Script_Of (Before) /= 0
               then
                  Result := Result - 4;
               end if;
               Before := Character'Pos (Char);
               Was_High := False;
               Index := Index + 1;
            elsif Is_Double (Set) then
               Code := Pair_Code (Set, Index, Last);
               Class := Class_Of (Code);
               High := High + 1;
               Foreign := Foreign + 1;
               if Class = Nothing then
                  Result := Result - 6;
                  Index := Index + 1;
               else
                  --  One alone between ASCII letters is a letter and its
                  --  neighbour, read together.
                  if Before in 97 .. 122 and then Index + 2 <= Last and then Data (Index + 2) in 'a' .. 'z' then
                     Result := Result - 5;
                  else
                     Result := Result + (if Class = Point then 1 elsif Class = Sign then -2
                                         else Integer (T.Weight (Unit (Code))));
                  end if;
                  Index := Index + 2;
               end if;
               Before := 16#4E00#;
            else
               Code := Natural (T.Single (Set, Char));
               Class := Class_Of (Code);
               High := High + 1;
               if Script_Of (Code) /= 0 then
                  Foreign := Foreign + 1;
               end if;
               Next_Class :=
                 (if Index = Last then White else Class_Of (Single_Code (Set, Data (Index + 1))));
               case Class is
                  when Nothing =>
                     Result := Result - 6;
                  when Upper | Lower | Letter | Ideograph | Rare_Ideograph =>
                     Result := Result + Integer (T.Weight (Unit (Code)));
                     if Is_Final (Code) and then Is_Letter (Next_Class) then
                        Result := Result - 7;
                     end if;
                     if Class = Upper and then Class_Of (Before) = Lower then
                        Result := Result - 5;
                     end if;
                     if Is_Letter (Class_Of (Before)) and then Script_Of (Before) /= Script_Of (Code) then
                        Result := Result - 6;
                     end if;
                     if Was_High and then Script_Of (Code) = 0 then
                        Result := Result - 3;
                     end if;
                  when Mark | Digit =>
                     Result := Result + 1;
                  when White =>
                     null;
                  when Point =>
                     if Is_Letter (Class_Of (Before)) and then Is_Letter (Next_Class) then
                        Result := Result + (if Code = 16#2019# then 2 else -4);
                     elsif Is_Letter (Class_Of (Before)) or else Is_Letter (Next_Class) then
                        Result := Result + 1;
                     end if;
                  when Sign =>
                     Result := Result - (if Is_Letter (Class_Of (Before)) or else Is_Letter (Next_Class) then 5 else 1);
               end case;
               Before := Code;
               Was_High := True;
               Index := Index + 1;
            end if;
         end;
      end loop;
      --  Letters by chance are worth 1 to 2 each.
      return (if Result * 2 >= (if Foreign * 2 > High then High * 4 else High) then Result else -1);
   end Score;

   --  Whether a run's bytes outside ASCII are mostly one of them over and
   --  over, as what fills a gap is.
   function Is_Filling (First : Positive; Last : Natural) return Boolean is
      High     : Natural := 0;
      Repeated : Natural := 0;
   begin
      for Index in First .. Last loop
         if Character'Pos (Data (Index)) >= 128 then
            High := High + 1;
            if Index > First and then Data (Index) = Data (Index - 1) then
               Repeated := Repeated + 1;
            end if;
         end if;
      end loop;
      return Repeated >= 4 and then Repeated * 3 >= High;
   end Is_Filling;

   --  Whether a run is worth judging a set by: words in ASCII with some
   --  other bytes between, or mostly other bytes.
   function Tells (First : Positive; Last : Natural) return Boolean is
      High    : Natural := 0;
      Letters : Natural := 0;
      Count   : constant Natural := Last - First + 1;
   begin
      if Count < 5 or else Is_Even (First) or else Is_Filling (First, Last) then
         return False;
      end if;
      for Index in First .. Last loop
         if Character'Pos (Data (Index)) >= 128 then
            High := High + 1;
         elsif Data (Index) in 'a' .. 'z' | 'A' .. 'Z' | ' ' then
            Letters := Letters + 1;
         end if;
      end loop;
      return High > 0 and then (Letters * 2 >= Count or else High * 2 >= Count);
   end Tells;

   procedure Judge_Utf8 (First : Positive; Last : Natural; Good, Bad : out Natural) is
      Index : Integer := First;
      Code  : Natural;
      From  : Integer;
   begin
      Good := 0;
      Bad := 0;
      while Index <= Last loop
         if Character'Pos (Data (Index)) < 128 then
            Index := Index + 1;
         else
            From := Index;
            Guikit.Utf8.Decode_Next_Codepoint
              (Data (First .. Last), Index, Code, Replacement_Codepoint => Natural'Last);
            if Code = Natural'Last or else Class_Of (Code) = Nothing then
               --  A character the run's end cut off is no fault.
               if From + 3 <= Last then
                  Bad := Bad + 1;
               end if;
            else
               Good := Good + 1;
            end if;
            Index := Integer'Max (Index, From + 1);
         end if;
      end loop;
   end Judge_Utf8;

   procedure Put_Utf8 (First : Positive; Last : Natural; Least : Positive) is
      Index : Integer := First;
      Code  : Natural;
      From  : Integer;
   begin
      while Index <= Last loop
         From := Index;
         if Character'Pos (Data (Index)) < 128 then
            Code := Character'Pos (Data (Index));
            Index := Index + 1;
         else
            Guikit.Utf8.Decode_Next_Codepoint
              (Data (First .. Last), Index, Code, Replacement_Codepoint => Natural'Last);
            Index := Integer'Max (Index, From + 1);
         end if;
         if Code = 16#FEFF# then
            null;
         elsif Code = Natural'Last or else (Class_Of (Code) = Nothing and then Code < 16#E000#) then
            End_Piece (Least);
         else
            Add (Code);
         end if;
      end loop;
      End_Piece (Least);
   end Put_Utf8;

   --  Only the run's ASCII, divided at any other byte.
   procedure Put_Ascii (First : Positive; Last : Natural; Least : Positive) is
   begin
      for Index in First .. Last loop
         if Character'Pos (Data (Index)) < 128 then
            Add (Character'Pos (Data (Index)));
         else
            End_Piece (Least);
         end if;
      end loop;
      End_Piece (Least);
   end Put_Ascii;

   procedure Put_In_Set (Set : Known_Set; First : Positive; Last : Natural) is
      Index : Positive := First;
      Code  : Natural;
   begin
      while Index <= Last loop
         Code := 0;
         if Is_Double (Set) and then Character'Pos (Data (Index)) >= 128 then
            Code := Pair_Code (Set, Index, Last);
            if Code /= 0 then
               Index := Index + 1;
            end if;
         else
            Code := Single_Code (Set, Data (Index));
         end if;
         Index := Index + 1;
         if Class_Of (Code) = Nothing then
            End_Piece;
         else
            Add (Code);
         end if;
      end loop;
      End_Piece;
   end Put_In_Set;

   procedure Put_Run (First : Positive; Last : Natural) is
      Luck      : constant Boolean := Is_Even (First);
      Least     : constant Positive := (if Luck then Least_By_Luck else Least_Characters);
      Good, Bad : Natural;

      --  The set a passage is in by itself, where the file's does not read it.
      function Own_Set return Set_Number is
         Most   : constant Natural := Natural'Min (Last, First + 20_000);
         Result : Set_Number := No_Set;
         Best   : Integer := Least_Own_Score;
      begin
         if T.Known and then Last - First >= 16 and then Tells (First, Most) then
            for Set in Known_Set loop
               if Score (Set, First, Most) > Best then
                  Best := Score (Set, First, Most);
                  Result := Set;
               end if;
            end loop;
         end if;
         return Result;
      end Own_Set;

      Own : Set_Number;
   begin
      if Last - First + 1 < Least then
         return;
      elsif (for all Index in First .. Last => Character'Pos (Data (Index)) < 128) then
         Put_Ascii (First, Last, Least);
         return;
      end if;
      Judge_Utf8 (First, Last, Good, Bad);
      if Good > 0 and then Bad * 8 <= Good and then (not Luck or else Good >= 4) then
         Put_Utf8 (First, Last, Least);
      elsif not Luck and then Chosen /= No_Set and then Score (Chosen, First, Last) > 0
        and then (Last - First >= 5 or else Tells (First, Last)) and then not Is_Filling (First, Last)
      then
         Put_In_Set (Chosen, First, Last);
      else
         Own := (if Luck then No_Set else Own_Set);
         if Own = No_Set then
            Put_Ascii (First, Last, Least);
         else
            Put_In_Set (Own, First, Last);
         end if;
      end if;
   end Put_Run;

   --  Go through the runs of text bytes outside the wide runs, and hand the
   --  wide ones over where they come.
   procedure Walk
     (Bytes : not null access procedure (First : Positive; Last : Natural);
      Wide  : access procedure (Run : Wide_Run))
   is
      From : Positive := Data'First;

      procedure Walk_To (Stop : Natural) is
         Index : Positive := From;
         First : Positive;
      begin
         while Index <= Stop loop
            if Is_Text_Byte (Data (Index)) then
               First := Index;
               while Index <= Stop and then Is_Text_Byte (Data (Index)) loop
                  Index := Index + 1;
               end loop;
               Bytes (First, Index - 1);
            else
               Index := Index + 1;
            end if;
         end loop;
      end Walk_To;
   begin
      for Run of Wide_Runs loop
         Walk_To (Run.First - 1);
         if Wide /= null then
            Wide (Run);
         end if;
         From := Run.Last + 1;
      end loop;
      Walk_To (Data'Last);
   end Walk;

   --  The set the file's text is in: the one most of it reads best in.
   procedure Choose_Set is
      Sums   : array (Known_Set) of Long_Long_Integer := [others => 0];
      Judged : Natural := 0;

      procedure Judge (First : Positive; Last : Natural) is
         --  A long run is judged by its beginning.
         Stop      : constant Natural := Natural'Min (Last, First + 200_000);
         Good, Bad : Natural;
      begin
         if Judged < Most_Judged and then Tells (First, Stop) then
            Judge_Utf8 (First, Stop, Good, Bad);
            if Good > 0 and then Bad * 8 <= Good then
               return;
            end if;
            Judged := Judged + (Stop - First + 1);
            for Set in Known_Set loop
               --  Squared, as one sentence says more than many short runs that
               --  may be chance.
               Sums (Set) := Sums (Set) + Long_Long_Integer (Integer'Max (0, Score (Set, First, Stop))) ** 2;
            end loop;
         end if;
      end Judge;

      Best : Long_Long_Integer := 0;
   begin
      if not T.Known then
         return;
      end if;
      Walk (Judge'Access, null);
      for Set in Known_Set loop
         if Sums (Set) > Best then
            Best := Sums (Set);
            Chosen := Set;
         end if;
      end loop;
   end Choose_Set;

   --  Mark the blocks whose bytes are as even as chance makes them.
   procedure Note_Even_Blocks is
      type Counts is array (Character) of Natural;
   begin
      for Number in Even_Blocks'Range loop
         declare
            First : constant Natural := Data'First + Number * Block;
            Last  : constant Natural := Natural'Min (Data'Last, First + Block - 1);
            Each  : Counts := [others => 0];
            Sum   : Long_Long_Integer := 0;
            Size  : constant Integer := Last - First + 1;
         begin
            if Size >= 1_024 then
               for Index in First .. Last loop
                  Each (Data (Index)) := Each (Data (Index)) + 1;
               end loop;
               for Count of Each loop
                  Sum := Sum + Long_Long_Integer (Count) * Long_Long_Integer (Count);
               end loop;
               --  Of even bytes a pair is equal once in 256; of text, far
               --  more often.
               Even_Blocks (Number) :=
                 (Sum - Long_Long_Integer (Size)) * 180 < Long_Long_Integer (Size) * Long_Long_Integer (Size);
            end if;
         end;
      end loop;
   end Note_Even_Blocks;
begin
   if Data'Length >= Least_Characters then
      Note_Even_Blocks;
      Find_Wide_Runs;
      Choose_Set;
      Walk (Put_Run'Access, Put_Wide'Access);
   end if;
end Find;
