with Ada.Containers.Vectors;
with Ada.Streams.Stream_IO;
with Ada.Strings.Unbounded;
with Ada.Unchecked_Deallocation;
with Ada.Wide_Wide_Characters.Handling;

with Guikit.Utf8;

with Hostkit.Fs;

with Files.Diagnostics;

package body Files.Text_Extraction is
   use Ada.Strings.Unbounded;
   use Interfaces;

   ------------
   -- Tables --
   ------------

   --  Letters common in the languages written with them, the most common
   --  first: they tell the character sets apart.
   Most_Frequent_Letters : constant Wide_Wide_String :=
     "éèêäöüßåæřěłąęñçãı" & "αοιετσηνρ" & "оеаинтсрвл" & "יוהלאתרשמב" & "اليونرمتبد"
     & "านรอกเงมยลวด่้";
   Frequent_Letters : constant Wide_Wide_String :=
     "áíóúàøõâîôûëïśżźćńčšžýůőűşğţță" & "υκπμλςάίόέήύώ" & "кмдпуя" & "סعهةفكقحسأ" & "ทสตะปบคหีิัุู";
   Usual_Letters : constant Wide_Wide_String :=
     "ùìòœďťňľ" & "γδθφχωβξζψ" & "ыьгзбчйхжшюіїєў" & "גדזחטכנסעפצקםןךףץ" & "شصضطظغجخذزؤئىآإ"
     & "พชจขใไผฟถธณศษ์ึื็ๆโแซฉฐญฎ";

   --  Characters most common in Chinese and Korean text, whose sets give the
   --  same bytes to different characters.
   Frequent_Ideographs : constant Wide_Wide_String :=
     "的一是不了在人有我他这个们中来上大为和国地到以说时要就出会可也你对生能而子那得于着下自之年过发后作里用道行"
     & "所然家种事成方多经么去法学如都同现当没动面起看定天分还进好小部其些主样理心她本前开但因只从想实"
     & "這個們來為國時會對說學經麼發後過還進開從實東車門電話日月本者社会員新年高長"
     & "이다는을의에가를은고하지기한도로서인사대리나어일시과자아수정보그해있니습게라만여";

   Header : constant String := "FILES-ENCODINGS-1" & ASCII.LF;

   Name_Length : constant := 16;

   --  GBK and the others in the table's order.
   Euc_Jp : constant := 2;
   Gbk    : constant := 3;
   Big5   : constant := 4;
   Euc_Kr : constant := 5;

   function Class_From_Unicode (Code : Natural) return Character_Class is
      package Handling renames Ada.Wide_Wide_Characters.Handling;
      Char : constant Wide_Wide_Character := Wide_Wide_Character'Val (Code);
   begin
      if Code in 9 | 10 | 13 | 32 | 16#A0# | 16#3000# or else Code in 16#2000# .. 16#200A# then
         return White;
      elsif Code < 32 or else Code in 16#7F# .. 16#9F# or else Code in 16#D800# .. 16#F8FF#
        or else Code in 16#FFF0# .. 16#FFFF# or else Code = 16#FEFF#
      then
         return Nothing;
      elsif Code in 16#3400# .. 16#9FFF# | 16#F900# .. 16#FAFF# | 16#AC00# .. 16#D7A3# then
         return Rare_Ideograph;
      elsif Code in 16#3041# .. 16#30FF# | 16#31F0# .. 16#31FF# | 16#FF66# .. 16#FF9F# then
         return Ideograph;
      elsif Code in 16#30# .. 16#39# or else (Code < 16#3000# and then Handling.Is_Decimal_Digit (Char)) then
         return Digit;
      elsif Handling.Is_Upper (Char) then
         return Upper;
      elsif Handling.Is_Lower (Char) then
         return Lower;
      elsif Handling.Is_Letter (Char) then
         return Letter;
      elsif Handling.Is_Mark (Char) then
         return Mark;
      elsif Code < 16#7F# or else Code in 16#2010# .. 16#2027# | 16#2030# .. 16#205E# | 16#20AC# | 16#2122#
        or else Code in 16#A7# | 16#A9# | 16#AB# | 16#AE# | 16#B0# | 16#B7# | 16#BB# | 16#BF# | 16#A1# | 16#A3#
        or else Code in 16#3001# .. 16#301F# | 16#FF01# .. 16#FF65#
        or else Code in 16#0589# .. 16#05F4# | 16#0600# .. 16#06FF# | 16#0964# .. 16#0965#
      then
         return Point;
      elsif Handling.Is_Graphic (Char) then
         return Sign;
      else
         return Nothing;
      end if;
   end Class_From_Unicode;

   procedure Load (Tables : in out Character_Tables; Path : String; Loaded : out Boolean) is
      package Stream_IO renames Ada.Streams.Stream_IO;
      use Ada.Streams;
      File : Stream_IO.File_Type;
      Data : constant Table_Access := new Table_Data;

      procedure Usual (Set : Positive; Leads_From, Leads_To, Trails_From : Character) is
      begin
         for Lead in Leads_From .. Leads_To loop
            for Trail in Trails_From .. Character'Val (16#FE#) loop
               declare
                  Code : constant Unit := Data.Double (Set, Lead, Trail);
               begin
                  if Data.Class (Code) = Rare_Ideograph then
                     Data.Class (Code) := Ideograph;
                     Data.Weight (Code) := 3;
                  end if;
               end;
            end loop;
         end loop;
      end Usual;

      --  A capital counts less than its small letter.
      procedure Weigh (Letters : Wide_Wide_String; Weight : Interfaces.Integer_8) is
      begin
         for Char of Letters loop
            declare
               Code  : constant Unit := Wide_Wide_Character'Pos (Char);
               Large : constant Unit :=
                 Unit (Natural'Min (16#FFFF#, Wide_Wide_Character'Pos
                                                (Ada.Wide_Wide_Characters.Handling.To_Upper (Char))));
            begin
               Data.Weight (Code) := Weight;
               if Large /= Code and then Large >= 128 then
                  Data.Weight (Large) := Interfaces.Integer_8'Max (1, Weight - 2);
               end if;
            end;
         end loop;
      end Weigh;
   begin
      Loaded := False;
      Tables.Data := Data;
      for Code in Unit loop
         Data.Class (Code) := Class_From_Unicode (Natural (Code));
         Data.Weight (Code) :=
           (case Data.Class (Code) is
               when Upper | Lower | Letter => 1,
               when Ideograph              => (if Code <= 16#309F# then 7 else 4),
               when Rare_Ideograph         => -1,
               when others                 => 0);
      end loop;
      Weigh (Usual_Letters, 2);
      Weigh (Frequent_Letters, 3);
      Weigh (Most_Frequent_Letters, 4);

      Hostkit.Fs.Open_Stream (File, Stream_IO.In_File, Path);
      declare
         Size  : constant Stream_Element_Offset := Stream_Element_Offset (Stream_IO.Size (File));
         --  In the heap: a quarter of a megabyte.
         type Bytes_Access is access Stream_Element_Array;
         procedure Free is new Ada.Unchecked_Deallocation (Stream_Element_Array, Bytes_Access);
         Held  : Bytes_Access := new Stream_Element_Array (1 .. Stream_Element_Offset'Min (Size, 1_000_000));
         Bytes : Stream_Element_Array renames Held.all;
         Last  : Stream_Element_Offset;
         Next  : Stream_Element_Offset := Header'Length + 2;

         procedure Take (Code : out Unit) is
         begin
            Code := Shift_Left (Unit (Bytes (Next)), 8) or Unit (Bytes (Next + 1));
            Next := Next + 2;
         end Take;
      begin
         Stream_IO.Read (File, Bytes, Last);
         Stream_IO.Close (File);
         for Index in Header'Range loop
            if Character'Val (Bytes (Stream_Element_Offset (Index))) /= Header (Index) then
               Free (Held);
               return;
            end if;
         end loop;
         for Set in Data.Single'Range (1) loop
            Next := Next + Name_Length;
            for Char in Data.Single'Range (2) loop
               Take (Data.Single (Set, Char));
            end loop;
         end loop;
         for Char in Character loop
            Take (Data.Ebcdic (Char));
         end loop;
         for Set in Data.Double'Range (1) loop
            Next := Next + Name_Length;
            for Lead in Data.Double'Range (2) loop
               for Trail in Data.Double'Range (3) loop
                  Take (Data.Double (Set, Lead, Trail));
               end loop;
            end loop;
         end loop;
         Free (Held);
      exception
         when others =>
            Free (Held);
            raise;
      end;
      --  Each set lists the characters in use first.
      Usual (Gbk, Character'Val (16#B0#), Character'Val (16#D7#), Character'Val (16#A1#));
      Usual (Euc_Jp, Character'Val (16#B0#), Character'Val (16#CF#), Character'Val (16#A1#));
      Usual (Big5, Character'Val (16#A4#), Character'Val (16#C6#), Character'Val (16#40#));
      Usual (Euc_Kr, Character'Val (16#B0#), Character'Val (16#C8#), Character'Val (16#A1#));
      Weigh (Frequent_Ideographs, 8);
      Data.Known := True;
      Loaded := True;
   exception
      when Error : others =>
         Files.Diagnostics.Note (Error, "Files.Text_Extraction");
         if Stream_IO.Is_Open (File) then
            Stream_IO.Close (File);
         end if;
   end Load;

   procedure Find
     (Tables : Character_Tables;
      Data   : String;
      Put    : not null access procedure (Text : String)) is separate;

end Files.Text_Extraction;
