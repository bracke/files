separate (Files.File_System.Readable_Text)
function Decoded (Text : String) return String is
   --  The names a web page may use beside XML's own five: those of the
   --  characters 160 to 255 in order, then others with their codes.
   Latin : constant String :=
     "/nbsp/iexcl/cent/pound/curren/yen/brvbar/sect/uml/copy/ordf/laquo/not/shy/reg/macr/deg/plusmn/sup2/sup3/acute"
     & "/micro/para/middot/cedil/sup1/ordm/raquo/frac14/frac12/frac34/iquest/Agrave/Aacute/Acirc/Atilde/Auml/Aring"
     & "/AElig/Ccedil/Egrave/Eacute/Ecirc/Euml/Igrave/Iacute/Icirc/Iuml/ETH/Ntilde/Ograve/Oacute/Ocirc/Otilde/Ouml"
     & "/times/Oslash/Ugrave/Uacute/Ucirc/Uuml/Yacute/THORN/szlig/agrave/aacute/acirc/atilde/auml/aring/aelig/ccedil"
     & "/egrave/eacute/ecirc/euml/igrave/iacute/icirc/iuml/eth/ntilde/ograve/oacute/ocirc/otilde/ouml/divide/oslash"
     & "/ugrave/uacute/ucirc/uuml/yacute/thorn/yuml/";
   Further : constant String :=
     "/amp=38/lt=60/gt=62/quot=34/apos=39/OElig=338/oelig=339/Scaron=352/scaron=353/Yuml=376/circ=710/tilde=732"
     & "/ensp=8194/emsp=8195/thinsp=8201/zwnj=8204/zwj=8205/lrm=8206/rlm=8207/ndash=8211/mdash=8212/lsquo=8216"
     & "/rsquo=8217/sbquo=8218/ldquo=8220/rdquo=8221/bdquo=8222/dagger=8224/Dagger=8225/bull=8226/hellip=8230"
     & "/permil=8240/prime=8242/Prime=8243/lsaquo=8249/rsaquo=8250/euro=8364/trade=8482/larr=8592/uarr=8593"
     & "/rarr=8594/darr=8595/minus=8722/infin=8734/ne=8800/le=8804/ge=8805/";
   Longest_Name : constant := 10;
   Soft_Hyphen  : constant := 16#AD#;

   --  The code a name between "&" and ";" stands for; 0 for none.
   function Code_Of (Name : String) return Natural is
      Place : Natural;
   begin
      if Name'Length > 1 and then Name (Name'First) = '#' then
         return
           (if Name (Name'First + 1) in 'x' | 'X'
            then Natural'Value ("16#" & Name (Name'First + 2 .. Name'Last) & "#")
            else Natural'Value (Name (Name'First + 1 .. Name'Last)));
      end if;
      Place := Index (Further, "/" & Name & "=");
      if Place > 0 then
         Place := Place + Name'Length + 2;
         return Natural'Value (Further (Place .. Index (Further, "/", Place) - 1));
      end if;
      Place := Index (Latin, "/" & Name & "/");
      return (if Place = 0 then 0 else 159 + Ada.Strings.Fixed.Count (Latin (Latin'First .. Place), "/"));
   exception
      when Constraint_Error =>
         return 0;
   end Code_Of;

   Result : Unbounded_String;
   At_Pos : Positive := Text'First;
begin
   if Index (Text, "&") = 0 then
      return Text;
   end if;
   while At_Pos <= Text'Last loop
      declare
         Mark : constant Natural := Index (Text, "&", At_Pos);
         Stop : constant Natural := (if Mark = 0 then 0 else Index (Text, ";", Mark));
         Code : constant Natural :=
           (if Stop in Mark + 2 .. Mark + Longest_Name then Code_Of (Text (Mark + 1 .. Stop - 1)) else 0);
      begin
         if Mark = 0 then
            Append (Result, Text (At_Pos .. Text'Last));
            exit;
         end if;
         Append (Result, Text (At_Pos .. Mark - 1));
         if Code in 1 .. 16#D7FF# | 16#E000# .. 16#10_FFFF# then
            --  A place a word may be broken at is none where no line ends.
            if Code /= Soft_Hyphen then
               Append
                 (Result,
                  Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Encode
                    (Wide_Wide_String'[1 => Wide_Wide_Character'Val (Code)]));
            end if;
            At_Pos := Stop + 1;
         else
            Append (Result, '&');
            At_Pos := Mark + 1;
         end if;
      end;
   end loop;
   return To_String (Result);
end Decoded;
