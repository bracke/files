with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;

with Files.Text_Case;

package body Files.Prompts is

   use Ada.Strings.Unbounded;

   --  Name against one pattern, both already folded.
   function Glob (Name : String; Pattern : String) return Boolean is
      --  The classic two-pointer match, going back to the last "*" on a
      --  mismatch: linear in practice, no recursion.
      N, P       : Natural := 0;
      Star       : Integer := -1;
      Star_Match : Natural := 0;
   begin
      while N < Name'Length loop
         if P < Pattern'Length
           and then (Pattern (Pattern'First + P) = '?' or else Pattern (Pattern'First + P) = Name (Name'First + N))
         then
            N := N + 1;
            P := P + 1;
         elsif P < Pattern'Length and then Pattern (Pattern'First + P) = '*' then
            Star := P;
            Star_Match := N;
            P := P + 1;
         elsif Star >= 0 then
            P := Star + 1;
            Star_Match := Star_Match + 1;
            N := Star_Match;
         else
            return False;
         end if;
      end loop;
      while P < Pattern'Length and then Pattern (Pattern'First + P) = '*' loop
         P := P + 1;
      end loop;
      return P = Pattern'Length;
   end Glob;

   function Matches (Name : String; Pattern : String) return Boolean is
      Folded_Name : constant String := Files.Text_Case.Fold_Case (Name);
      First       : Positive := Pattern'First;
   begin
      while First <= Pattern'Last loop
         declare
            Stop : Natural := Ada.Strings.Fixed.Index (Pattern (First .. Pattern'Last), ";");
         begin
            if Stop = 0 then
               Stop := Pattern'Last + 1;
            end if;
            declare
               One : constant String :=
                 Files.Text_Case.Fold_Case (Ada.Strings.Fixed.Trim (Pattern (First .. Stop - 1), Ada.Strings.Both));
            begin
               if One /= "" then
                  if Ada.Strings.Fixed.Index (One, "*") = 0 and then Ada.Strings.Fixed.Index (One, "?") = 0 then
                     if Ada.Strings.Fixed.Index (Folded_Name, One) > 0 then
                        return True;
                     end if;
                  elsif Glob (Folded_Name, One) then
                     return True;
                  end if;
               end if;
            end;
            First := Stop + 1;
         end;
      end loop;
      return False;
   end Matches;

   --  Name's stem and extension: "photo.jpg" is "photo" and "jpg"; a name
   --  with no dot past its first character has no extension.
   procedure Split (Name : String; Stem : out Unbounded_String; Extension : out Unbounded_String) is
      Dot : constant Natural := Ada.Strings.Fixed.Index (Name, ".", Ada.Strings.Backward);
   begin
      if Dot <= Name'First or else Dot = Name'Last then
         Stem := To_Unbounded_String (Name);
         Extension := Null_Unbounded_String;
      else
         Stem := To_Unbounded_String (Name (Name'First .. Dot - 1));
         Extension := To_Unbounded_String (Name (Dot + 1 .. Name'Last));
      end if;
   end Split;

   --  Number padded with zeros to at least Width digits.
   function Padded (Number : Positive; Width : Positive) return String is
      Image : constant String := Positive'Image (Number);
      Text  : constant String := Image (Image'First + 1 .. Image'Last);
   begin
      return (if Text'Length >= Width then Text else [1 .. Width - Text'Length => '0'] & Text);
   end Padded;

   --  Template's new name for Name, the Number-th.
   function From_Template (Name : String; Template : String; Number : Positive) return String is
      Stem      : Unbounded_String;
      Extension : Unbounded_String;
      Result    : Unbounded_String;
      Index     : Positive := Template'First;
   begin
      Split (Name, Stem, Extension);
      while Index <= Template'Last loop
         if Template (Index) = '#' then
            declare
               Run : Natural := 0;
            begin
               while Index <= Template'Last and then Template (Index) = '#' loop
                  Run := Run + 1;
                  Index := Index + 1;
               end loop;
               Append (Result, Padded (Number, Run));
            end;
         else
            if Template (Index) = '*' then
               Append (Result, Stem);
            else
               Append (Result, Template (Index));
            end if;
            Index := Index + 1;
         end if;
      end loop;
      if Ada.Strings.Fixed.Index (Template, ".") = 0 and then Length (Extension) > 0 then
         Append (Result, "." & Extension);
      end if;
      return To_String (Result);
   end From_Template;

   function Renamed
     (Names    : Files.Types.String_Vectors.Vector;
      Template : String;
      Taken    : Files.Types.String_Vectors.Vector;
      Problem  : out Rename_Problem)
      return Files.Types.String_Vectors.Vector
   is
      Slash  : constant Natural := Ada.Strings.Fixed.Index (Template, "/");
      Result : Files.Types.String_Vectors.Vector;
   begin
      Problem := No_Problem;
      if Template = "" or else Template = "/" then
         Problem := Rename_Empty;
         return Names;
      end if;
      for Index in Names.First_Index .. Names.Last_Index loop
         declare
            Name : constant String := To_String (Names (Index));
            New_Name : constant String :=
              (if Slash > 0 then Name else From_Template (Name, Template, Index - Names.First_Index + 1));
         begin
            Result.Append (To_Unbounded_String (New_Name));
         end;
      end loop;
      if Slash > 0 then
         --  The replacement, applied with the text before the slash found
         --  anywhere in each name.
         declare
            Old_Text : constant String := Template (Template'First .. Slash - 1);
            New_Text : constant String := Template (Slash + 1 .. Template'Last);
         begin
            for Index in Result.First_Index .. Result.Last_Index loop
               declare
                  Name : Unbounded_String := Result (Index);
                  From : Positive := 1;
                  Hit  : Natural;
               begin
                  if Old_Text /= "" then
                     loop
                        exit when From > Length (Name);
                        Hit := Ada.Strings.Unbounded.Index (Name, Old_Text, From);
                        exit when Hit = 0;
                        Replace_Slice (Name, Hit, Hit + Old_Text'Length - 1, New_Text);
                        From := Hit + New_Text'Length;
                     end loop;
                  end if;
                  Result.Replace_Element (Index, Name);
               end;
            end loop;
         end;
      end if;
      --  Every name one the folder can hold, none twice, none another's.
      for Index in Result.First_Index .. Result.Last_Index loop
         declare
            Name : constant String := To_String (Result (Index));
         begin
            if Name = "" or else Name = "." or else Name = ".."
              or else Ada.Strings.Fixed.Index (Name, "/") > 0
              or else Ada.Strings.Fixed.Index (Name, "\") > 0
            then
               Problem := Rename_Invalid;
               return Result;
            end if;
            for Other in Result.First_Index .. Index - 1 loop
               if Files.Text_Case.Fold_Case (To_String (Result (Other))) = Files.Text_Case.Fold_Case (Name) then
                  Problem := Rename_Duplicate;
                  return Result;
               end if;
            end loop;
            if Taken.Contains (Result (Index)) and then not Names.Contains (Result (Index)) then
               Problem := Rename_Taken;
               return Result;
            end if;
         end;
      end loop;
      return Result;
   end Renamed;

   function Server_Address (Text : String) return String is
      Typed : constant String := Ada.Strings.Fixed.Trim (Text, Ada.Strings.Both);
      Mark  : constant Natural := Ada.Strings.Fixed.Index (Typed, "://");

      --  Server and what follows, with / between: Rest's first character
      --  must start a server's name.
      function Smb (Rest : String) return String is
         Path : String := Rest;
      begin
         for Item of Path loop
            if Item = '\' then
               Item := '/';
            end if;
         end loop;
         if Path = "" or else Path (Path'First) in '/' | '.' | '~' | ':'
           or else Ada.Strings.Fixed.Index (Path, " ") in 1 .. Ada.Strings.Fixed.Index (Path & "/", "/")
         then
            return "";
         end if;
         return "smb://" & Path;
      end Smb;
   begin
      if Typed = "" then
         return "";
      elsif Mark > Typed'First then
         declare
            Scheme : constant String := Files.Text_Case.To_Lower_Ascii (Typed (Typed'First .. Mark - 1));
            Rest   : constant String := Typed (Mark + 3 .. Typed'Last);
         begin
            if Rest = "" or else (for some Item of Scheme => Item not in 'a' .. 'z' | '0' .. '9' | '+' | '-' | '.')
              or else Scheme = "file"
            then
               return "";
            end if;
            return (if Scheme = "ssh" then "sftp" else Scheme) & "://" & Rest;
         end;
      elsif Typed'Length > 2 and then Typed (Typed'First .. Typed'First + 1) in "\\" | "//" then
         return Smb (Typed (Typed'First + 2 .. Typed'Last));
      elsif Ada.Strings.Fixed.Index (Typed, "\") > 0
        or else (Typed'Length >= 2 and then Typed (Typed'First + 1) = ':')
      then
         --  A Windows path, not a server.
         return "";
      end if;
      return Smb (Typed);
   end Server_Address;

   function Without_Password (Address : String) return String is
      Mark  : constant Natural := Ada.Strings.Fixed.Index (Address, "://");
      First : constant Positive := (if Mark = 0 then Address'First else Mark + 3);
      Stop  : Natural := Ada.Strings.Fixed.Index (Address (First .. Address'Last), "/");
      Sign  : Natural;
      Colon : Natural;

      --  Whether Text can be a server's name, with its port when it has one.
      function Is_Server (Text : String) return Boolean is
         Port : constant Natural := Ada.Strings.Fixed.Index (Text, ":", Ada.Strings.Backward);
      begin
         return Port = 0 or else Text (Text'First) = '['
           or else (for all Item of Text (Port + 1 .. Text'Last) => Item in '0' .. '9');
      end Is_Server;
   begin
      if Stop = 0 then
         Stop := Address'Last + 1;
      end if;
      --  A password may hold an @ itself: the server's name follows the last.
      Sign := Ada.Strings.Fixed.Index (Address (First .. Stop - 1), "@", Ada.Strings.Backward);
      if not Is_Server (Address ((if Sign = 0 then First else Sign + 1) .. Stop - 1)) then
         --  user:pa/ss@host: what stands before the / is no server but the
         --  start of a password holding one.
         Sign := Ada.Strings.Fixed.Index (Address (First .. Address'Last), "@", Ada.Strings.Backward);
      end if;
      if Sign = 0 then
         return Address;
      end if;
      Colon := Ada.Strings.Fixed.Index (Address (First .. Sign - 1), ":");
      return (if Colon = 0 then Address else Address (Address'First .. Colon - 1) & Address (Sign .. Address'Last));
   end Without_Password;

   function Without_Password_In (Text : String; Address : String) return String is
      Shown  : constant String := Without_Password (Address);
      Rest   : Unbounded_String := To_Unbounded_String (Text);
      Result : Unbounded_String;
      Found  : Natural;
   begin
      --  The address as it was given, whatever its password holds.
      if Shown /= Address then
         loop
            Found := Index (Rest, Address);
            exit when Found = 0;
            Append (Result, Slice (Rest, 1, Found - 1) & Shown);
            Delete (Rest, 1, Found + Address'Length - 1);
         end loop;
         Rest := Result & Rest;
         Result := Null_Unbounded_String;
      end if;
      --  And any address spelled otherwise (its password escaped), up to
      --  the blank or quote that ends it.
      loop
         Found := Index (Rest, "://");
         exit when Found = 0;
         declare
            Line : constant String := To_String (Rest);
            Stop : Natural := Found;
         begin
            while Stop <= Line'Last and then Line (Stop) > ' ' and then Line (Stop) not in '"' | ''' | '<' | '>' loop
               Stop := Stop + 1;
            end loop;
            Append (Result, Line (1 .. Found - 1) & Without_Password (Line (Found .. Stop - 1)));
            Rest := To_Unbounded_String (Line (Stop .. Line'Last));
         end;
      end loop;
      return To_String (Result & Rest);
   end Without_Password_In;

   function Is_Hex (Text : String) return Boolean is
     (for all C of Text => C in '0' .. '9' | 'a' .. 'f' | 'A' .. 'F');

   function Checksum_Digits (Text : String) return String is
      First : Positive := Text'First;
      Last  : Natural;
   begin
      --  Each word may be it, and what stands behind a colon or an equals
      --  sign in one: "SHA256 (file) = ..." names the kind first.
      while First <= Text'Last loop
         if Text (First) in ' ' | ASCII.HT | ASCII.LF | ASCII.CR | ':' | '=' | '*' then
            First := First + 1;
         else
            Last := First;
            while Last < Text'Last
              and then Text (Last + 1) not in ' ' | ASCII.HT | ASCII.LF | ASCII.CR | ':' | '='
            loop
               Last := Last + 1;
            end loop;
            if Checksum_Name (Text (First .. Last)) /= "" and then Is_Hex (Text (First .. Last)) then
               return Files.Text_Case.To_Lower_Ascii (Text (First .. Last));
            end if;
            First := Last + 1;
         end if;
      end loop;
      return "";
   end Checksum_Digits;

   --  The number Text is, of 1 to 9 digits; -1 when it is none.
   function Number (Text : String) return Integer is
     (if Text'Length in 1 .. 9 and then (for all C of Text => C in '0' .. '9') then Integer'Value (Text) else -1);

   function Typed_Time (Text : String; Value : out Ada.Calendar.Time) return Boolean is
      type Part_Index is range 1 .. 6;
      Parts  : array (Part_Index) of Integer := [others => 0];
      Count  : Natural := 0;
      Typed  : constant String := Ada.Strings.Fixed.Trim (Text, Ada.Strings.Both);
      First  : Positive := Typed'First;
      Dotted : Boolean := False;

      --  What may stand before the part after Count.
      function Separates (C : Character) return Boolean is
        (case Count is
            when 1      => C = '-' or else C = '.',
            when 2      => C = (if Dotted then '.' else '-'),
            when 3      => C = ' ' or else (C = 'T' and then not Dotted),
            when 4 | 5  => C = ':',
            when others => False);
   begin
      Value := Ada.Calendar.Time_Of (1970, 1, 1);
      for Position in Typed'First .. Typed'Last + 1 loop
         if Position > Typed'Last or else Typed (Position) not in '0' .. '9' then
            if Count = 6 then
               return False;
            end if;
            Count := Count + 1;
            Parts (Part_Index (Count)) := Number (Typed (First .. Position - 1));
            if Parts (Part_Index (Count)) < 0 then
               return False;
            end if;
            exit when Position > Typed'Last;
            if not Separates (Typed (Position)) then
               return False;
            end if;
            Dotted := Dotted or else (Count = 1 and then Typed (Position) = '.');
            First := Position + 1;
         end if;
      end loop;
      --  A day alone, or with hours and minutes.
      if Count not in 3 | 5 | 6 then
         return False;
      end if;
      declare
         Year  : constant Integer := (if Dotted then Parts (3) else Parts (1));
         Month : constant Integer := Parts (2);
         Day   : constant Integer := (if Dotted then Parts (1) else Parts (3));
      begin
         if Year not in 1970 .. Ada.Calendar.Year_Number'Last
           or else Month not in Ada.Calendar.Month_Number
           or else Day not in Ada.Calendar.Day_Number
           or else Parts (4) > 23 or else Parts (5) > 59 or else Parts (6) > 59
         then
            return False;
         end if;
         --  A day the month does not have raises.
         Value := Ada.Calendar.Time_Of (Year, Month, Day, Duration (Parts (4) * 3600 + Parts (5) * 60 + Parts (6)));
         return True;
      exception
         when Ada.Calendar.Time_Error =>
            return False;
      end;
   end Typed_Time;

   function Time_Text (Value : Ada.Calendar.Time) return String is
      Year   : Ada.Calendar.Year_Number;
      Month  : Ada.Calendar.Month_Number;
      Day    : Ada.Calendar.Day_Number;
      Within : Ada.Calendar.Day_Duration;
      Second : Natural;

      function Two (Part : Natural) return String is
        ([Character'Val (48 + Part / 10), Character'Val (48 + Part mod 10)]);
   begin
      Ada.Calendar.Split (Value, Year, Month, Day, Within);
      Second := Natural'Min (Natural (Float'Floor (Float (Within))), 86_399);
      return Ada.Strings.Fixed.Trim (Year'Image, Ada.Strings.Both) & "-" & Two (Month) & "-" & Two (Day) & " "
        & Two (Second / 3600) & ":" & Two (Second / 60 mod 60) & ":" & Two (Second mod 60);
   end Time_Text;

   function Typed_Picture_Size (Text : String) return Picture_Size is
      Typed : constant String := Files.Text_Case.To_Lower_Ascii (Ada.Strings.Fixed.Trim (Text, Ada.Strings.Both));
      Cross : constant Natural := Ada.Strings.Fixed.Index (Typed, "x");

      function Part (Value : String) return Integer is (Number (Ada.Strings.Fixed.Trim (Value, Ada.Strings.Both)));
   begin
      if Typed = "" then
         return (others => <>);
      elsif Typed (Typed'Last) = '%' then
         return Result : Picture_Size do
            if Part (Typed (Typed'First .. Typed'Last - 1)) in 1 .. 1000 then
               Result := (Percent, Part (Typed (Typed'First .. Typed'Last - 1)), 0);
            end if;
         end return;
      elsif Cross > 0 then
         return Result : Picture_Size do
            if Part (Typed (Typed'First .. Cross - 1)) in 1 .. Max_Picture_Side
              and then Part (Typed (Cross + 1 .. Typed'Last)) in 1 .. Max_Picture_Side
            then
               Result := (Fit_Within, Part (Typed (Typed'First .. Cross - 1)), Part (Typed (Cross + 1 .. Typed'Last)));
            end if;
         end return;
      else
         return Result : Picture_Size do
            if Part (Typed) in 1 .. Max_Picture_Side then
               Result := (Longest_Side, Part (Typed), 0);
            end if;
         end return;
      end if;
   end Typed_Picture_Size;

   procedure Resized
     (Size       : Picture_Size;
      Width      : Positive;
      Height     : Positive;
      New_Width  : out Positive;
      New_Height : out Positive)
   is
      Wide : constant Long_Float := Long_Float (Width);
      High : constant Long_Float := Long_Float (Height);
      --  Never past the longest side a picture may have.
      Most : constant Long_Float := Long_Float (Max_Picture_Side) / Long_Float'Max (Wide, High);

      Factor : constant Long_Float :=
        Long_Float'Min
          (Most,
           (case Size.Kind is
               when No_Size      => 1.0,
               when Longest_Side => Long_Float (Size.Width) / Long_Float'Max (Wide, High),
               when Fit_Within   =>
                 Long_Float'Min (Long_Float (Size.Width) / Wide, Long_Float (Size.Height) / High),
               when Percent      => Long_Float (Size.Width) / 100.0));
   begin
      New_Width := Positive'Max (1, Integer (Wide * Factor));
      New_Height := Positive'Max (1, Integer (High * Factor));
   end Resized;

   function Typed_Crop (Text : String) return Crop_Area is
      Typed : constant String := Files.Text_Case.To_Lower_Ascii (Ada.Strings.Fixed.Trim (Text, Ada.Strings.Both));
      Colon : constant Natural := Ada.Strings.Fixed.Index (Typed, ":");
      Cross : constant Natural := Ada.Strings.Fixed.Index (Typed, "x");
      Plus  : constant Natural := Ada.Strings.Fixed.Index (Typed, "+");

      function Part (Value : String) return Integer is (Number (Ada.Strings.Fixed.Trim (Value, Ada.Strings.Both)));

      --  Width and height at either side of Mark, from First to Last.
      function Sides (Kind : Crop_Kind; Mark, Last : Natural) return Crop_Area is
         Wide : constant Integer := Part (Typed (Typed'First .. Mark - 1));
         High : constant Integer := Part (Typed (Mark + 1 .. Last));
      begin
         return
           (if Wide in 1 .. Max_Picture_Side and then High in 1 .. Max_Picture_Side
            then (Kind => Kind, Width => Wide, Height => High, others => 0)
            else (others => <>));
      end Sides;
   begin
      if Colon > 0 then
         return Sides (Shape, Colon, Typed'Last);
      elsif Cross = 0 then
         return (others => <>);
      elsif Plus = 0 then
         return Sides (Middle, Cross, Typed'Last);
      elsif Plus < Cross then
         return (others => <>);
      end if;
      declare
         Second : constant Natural := Ada.Strings.Fixed.Index (Typed (Plus + 1 .. Typed'Last), "+");
         Result : Crop_Area := Sides (Placed, Cross, Plus - 1);
         Left, Top : Integer;
      begin
         if Second = 0 or else Result.Kind = No_Crop then
            return (others => <>);
         end if;
         Left := Part (Typed (Plus + 1 .. Second - 1));
         Top := Part (Typed (Second + 1 .. Typed'Last));
         if Left not in 0 .. Max_Picture_Side or else Top not in 0 .. Max_Picture_Side then
            return (others => <>);
         end if;
         Result.Left := Left;
         Result.Top := Top;
         return Result;
      end;
   end Typed_Crop;

   procedure Place_Crop
     (Area       : Crop_Area;
      Width      : Positive;
      Height     : Positive;
      Left       : out Natural;
      Top        : out Natural;
      New_Width  : out Positive;
      New_Height : out Positive)
   is
      Wide : constant Long_Long_Integer := Long_Long_Integer (Width);
      High : constant Long_Long_Integer := Long_Long_Integer (Height);
      --  The sides asked for, 1 at least.
      Across : constant Long_Long_Integer := Long_Long_Integer (Positive'Max (1, Area.Width));
      Down   : constant Long_Long_Integer := Long_Long_Integer (Positive'Max (1, Area.Height));
   begin
      if Area.Kind = Shape then
         New_Width := Positive (Long_Long_Integer'Max (1, Long_Long_Integer'Min (Wide, High * Across / Down)));
         New_Height := Positive (Long_Long_Integer'Max (1, Long_Long_Integer'Min (High, Wide * Down / Across)));
      else
         New_Width := Positive (Long_Long_Integer'Min (Wide, Across));
         New_Height := Positive (Long_Long_Integer'Min (High, Down));
      end if;
      if Area.Kind = Placed then
         --  Past the edge it is moved back onto the picture.
         Left := Natural'Min (Area.Left, Width - New_Width);
         Top := Natural'Min (Area.Top, Height - New_Height);
      else
         Left := (Width - New_Width) / 2;
         Top := (Height - New_Height) / 2;
      end if;
   end Place_Crop;

   function Typed_Mode (Text : String; Mode : out Natural) return Boolean is
      Typed : constant String := Ada.Strings.Fixed.Trim (Text, Ada.Strings.Both);
   begin
      Mode := 0;
      if Typed'Length /= 3 or else (for some C of Typed => C not in '0' .. '7')
        or else Typed (Typed'First) < '4'
      then
         return False;
      end if;
      for C of Typed loop
         Mode := Mode * 8 + Character'Pos (C) - Character'Pos ('0');
      end loop;
      return True;
   end Typed_Mode;

   function Mode_In_Tree (Mode, Old : Natural; Folder : Boolean) return Natural is
      Result : Natural := Mode;
   begin
      if Folder or else Old / 8#100# mod 2 = 1 then
         --  Running beside reading, for the owner, the group and the others.
         for Place in 0 .. 2 loop
            if Mode / (4 * 8 ** Place) mod 2 = 1 and then Mode / 8 ** Place mod 2 = 0 then
               Result := Result + 8 ** Place;
            end if;
         end loop;
      end if;
      return Result + Old / 8#1000# * 8#1000#;
   end Mode_In_Tree;

   function Typed_Pages (Text : String) return Page_Choice is
      --  More than anyone types, and no more files than a folder takes.
      Most_Ranges : constant := 1_000;
      Last_Page   : constant := 999_999;

      function Trimmed (Value : String) return String is (Ada.Strings.Fixed.Trim (Value, Ada.Strings.Both));

      Typed  : constant String := Trimmed (Text);
      Parts  : constant Boolean := Ada.Strings.Fixed.Head (Typed, 1) = Each_Part_Mark;
      Start  : Positive := Typed'First + (if Parts then 1 else 0);
      Result : Page_Choice := (Kind => (if Parts then Each_Part else One_Document), others => <>);
   begin
      if Typed = Each_Page_Mark then
         return (Kind => Each_Page, others => <>);
      end if;
      loop
         declare
            Comma : constant Natural := Ada.Strings.Fixed.Index (Typed (Start .. Typed'Last), ",");
            Part  : constant String := Trimmed (Typed (Start .. (if Comma = 0 then Typed'Last else Comma - 1)));
            Dash  : constant Natural := Ada.Strings.Fixed.Index (Part, "-");
            First : constant Integer := Number (Trimmed (if Dash = 0 then Part else Part (Part'First .. Dash - 1)));
            --  "5-" goes on to the end.
            Open  : constant Boolean := Dash > 0 and then Dash = Part'Last;
            Last  : constant Integer :=
              (if Dash = 0 then First elsif Open then 0 else Number (Trimmed (Part (Dash + 1 .. Part'Last))));
         begin
            if First not in 1 .. Last_Page or else Last > Last_Page or else (not Open and then Last < First)
              or else Natural (Result.Ranges.Length) = Most_Ranges
            then
               return (others => <>);
            end if;
            Result.Ranges.Append (Page_Range'(First => First, Last => Last));
            exit when Comma = 0;
            Start := Comma + 1;
         end;
      end loop;
      return Result;
   end Typed_Pages;

end Files.Prompts;
