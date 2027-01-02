with Regexp;
with Ada.Strings.Fixed;
with Ada.Strings.Maps;
with Ada.Strings.Unbounded;

with GNAT.OS_Lib;

with Files.Calendar_Days;
with Files.Text_Case;
with Files.Timing;

package body Files.Filter_Terms is

   use Ada.Strings.Unbounded;
   use type Ada.Calendar.Time;

   function Asks_Time (Filter : Terms) return Boolean is
     (Filter.Newer_Than >= 0 or else Filter.Older_Than >= 0
      or else Filter.From_Time /= Files.Types.Unknown_Time
      or else Filter.Until_Time /= Files.Types.Unknown_Time);

   function Asks_Size (Filter : Terms) return Boolean is
     (Filter.Min_Size >= 0 or else Filter.Max_Size >= 0);

   function Has_Terms (Filter : Terms) return Boolean is
     (Asks_Size (Filter) or else Asks_Time (Filter) or else Filter.Of_Type /= Any_Type
      or else Length (Filter.Root) > 0 or else Length (Filter.Within) > 0 or else Length (Filter.Label) > 0
      or else Length (Filter.Note) > 0 or else Filter.Duplicates
      or else Filter.Leftover /= No_Leftover);

   function Is_Empty (Filter : Terms) return Boolean is
     (Filter.Words.Is_Empty and then Filter.Pattern.Is_Empty and then not Filter.Bad_Pattern
      and then not Asks_Size (Filter) and then not Asks_Time (Filter) and then Filter.Of_Type = Any_Type
      and then Length (Filter.Within) = 0 and then Length (Filter.Label) = 0 and then Length (Filter.Note) = 0
      and then not Filter.Duplicates and then Filter.Leftover = No_Leftover);

   function Is_Separator (Item : Character) return Boolean is
     (Item = '/' or else Item = GNAT.OS_Lib.Directory_Separator);

   --  Whether Path names a folder from the top: /x, or C:\x on a host that
   --  has drives.
   function Is_Whole_Path (Path : String) return Boolean is
     (Path /= ""
      and then (Is_Separator (Path (Path'First))
                or else (GNAT.OS_Lib.Directory_Separator = '\' and then Path'Length > 2
                         and then Path (Path'First + 1) = ':')));

   --  Digits, then a unit from Units (its factor), the whole of Text; False
   --  when Text is not that.
   procedure Amount
     (Text   : String;
      Is_Age : Boolean;
      Value  : out Long_Long_Integer;
      Valid  : out Boolean)
   is
      Last   : Natural := Text'First - 1;
      Number : Long_Long_Integer := 0;
      Factor : Long_Long_Integer;
   begin
      Value := 0;
      Valid := False;
      while Last < Text'Last and then Text (Last + 1) in '0' .. '9' loop
         Last := Last + 1;
         if Number > Long_Long_Integer'Last / 100 then
            return;
         end if;
         Number := Number * 10 + Character'Pos (Text (Last)) - Character'Pos ('0');
      end loop;
      if Last < Text'First then
         return;
      end if;
      declare
         Unit : constant String := Files.Text_Case.To_Lower_Ascii (Text (Last + 1 .. Text'Last));
      begin
         if Is_Age then
            if Unit = "h" then
               Factor := 3600;
            elsif Unit = "d" or else Unit = "" then
               Factor := 86_400;
            elsif Unit = "w" then
               Factor := 7 * 86_400;
            elsif Unit = "m" then
               Factor := 30 * 86_400;
            elsif Unit = "y" then
               Factor := 365 * 86_400;
            else
               return;
            end if;
         else
            if Unit = "" or else Unit = "b" then
               Factor := 1;
            elsif Unit in "k" | "kb" | "kib" then
               Factor := 1024;
            elsif Unit in "m" | "mb" | "mib" then
               Factor := 1024 ** 2;
            elsif Unit in "g" | "gb" | "gib" then
               Factor := 1024 ** 3;
            elsif Unit in "t" | "tb" | "tib" then
               Factor := 1024 ** 4;
            else
               return;
            end if;
         end if;
      end;
      if Number > Long_Long_Integer'Last / Factor then
         return;
      end if;
      Value := Number * Factor;
      Valid := True;
   end Amount;

   function Type_Named (Word : String) return Item_Type is
     (if Word in "folder" | "folders" | "dir" then Folder_Type
      elsif Word in "file" | "files" then File_Type
      elsif Word in "image" | "images" | "picture" | "pictures" | "photo" then Image_Type
      elsif Word in "audio" | "music" | "sound" then Audio_Type
      elsif Word in "video" | "videos" | "movie" then Video_Type
      elsif Word in "document" | "documents" | "doc" | "text" then Document_Type
      elsif Word in "archive" | "archives" then Archive_Type
      else Any_Type);

   --  A day, a month or a year (2026-12-24, 2026-12, 2026), or today or
   --  yesterday: when it begins, and when the next one does, by the local
   --  calendar.
   procedure Read_Days
     (Text  : String;
      First : out Ada.Calendar.Time;
      After : out Ada.Calendar.Time;
      Valid : out Boolean)
   is
      --  Text (From .. From + Count - 1) as a number, -1 when it is none.
      function Number (From : Positive; Count : Positive) return Integer is
        (if From + Count - 1 <= Text'Last
           and then (for all Item of Text (From .. From + Count - 1) => Item in '0' .. '9')
         then Integer'Value (Text (From .. From + Count - 1)) else -1);

      Year  : constant Integer := Number (Text'First, 4);
      Month : constant Integer := (if Text'Length >= 7 then Number (Text'First + 5, 2) else -1);
      Day   : constant Integer := (if Text'Length = 10 then Number (Text'First + 8, 2) else -1);
   begin
      First := Files.Types.Unknown_Time;
      After := Files.Types.Unknown_Time;
      Valid := False;
      if Text in "today" | "yesterday" then
         First := Files.Calendar_Days.Day_Start (Ada.Calendar.Clock);
         if Text = "yesterday" then
            After := First;
            First := Files.Calendar_Days.Days_Before (After, 1);
         else
            After := Files.Calendar_Days.Next_Day_Start (First);
         end if;
         Valid := True;
      elsif Year not in Ada.Calendar.Year_Number'First + 1 .. Ada.Calendar.Year_Number'Last - 1 then
         return;
      elsif Text'Length = 4 then
         First := Ada.Calendar.Time_Of (Year, 1, 1);
         After := Ada.Calendar.Time_Of (Year + 1, 1, 1);
         Valid := True;
      elsif Text'Length in 7 | 10 and then Text (Text'First + 4) = '-' and then Month in Ada.Calendar.Month_Number then
         if Text'Length = 7 then
            First := Ada.Calendar.Time_Of (Year, Month, 1);
            After :=
              (if Month = 12 then Ada.Calendar.Time_Of (Year + 1, 1, 1)
               else Ada.Calendar.Time_Of (Year, Month + 1, 1));
            Valid := True;
         elsif Text (Text'First + 7) = '-' and then Day in Ada.Calendar.Day_Number then
            --  Ada.Calendar.Time_Error for a day the month does not have.
            First := Ada.Calendar.Time_Of (Year, Month, Day);
            After := Files.Calendar_Days.Next_Day_Start (First);
            Valid := True;
         end if;
      end if;
   exception
      when Ada.Calendar.Time_Error =>
         Valid := False;
   end Read_Days;

   --  A day, or two with .. between them, either of which may be left out,
   --  into Result's From_Time and Until_Time; False when Text is neither.
   function Read_Span (Text : String; Result : in out Terms) return Boolean is
      Dots   : constant Natural := Ada.Strings.Fixed.Index (Text, "..");
      First  : constant String := (if Dots = 0 then Text else Text (Text'First .. Dots - 1));
      Last   : constant String := (if Dots = 0 then Text else Text (Dots + 2 .. Text'Last));
      From   : Ada.Calendar.Time := Files.Types.Unknown_Time;
      Before : Ada.Calendar.Time := Files.Types.Unknown_Time;
      Other  : Ada.Calendar.Time;
      Valid  : Boolean;
   begin
      if First = "" and then Last = "" then
         return False;
      end if;
      if First /= "" then
         Read_Days (First, From, Other, Valid);
         if not Valid then
            return False;
         end if;
      end if;
      if Last /= "" then
         Read_Days (Last, Other, Before, Valid);
         if not Valid then
            return False;
         end if;
      end if;
      Result.From_Time := From;
      Result.Until_Time := Before;
      return True;
   end Read_Span;

   --  Read Token (its quotes taken off) into Result as a term; False when
   --  it is none.
   function Read_Term (Token : String; Result : in out Terms) return Boolean is
      Lower : constant String := Files.Text_Case.To_Lower_Ascii (Token);
      Colon : constant Natural := Ada.Strings.Fixed.Index (Lower, ":");
      Sign  : constant Natural := Ada.Strings.Fixed.Index (Lower, Ada.Strings.Maps.To_Set ("<>"));
   begin
      if Colon > Lower'First and then Colon < Lower'Last then
         declare
            Key   : constant String := Lower (Lower'First .. Colon - 1);
            Value : constant String := Token (Token'First + (Colon + 1 - Lower'First) .. Token'Last);
         begin
            if Key in "type" | "kind" then
               declare
                  Wanted : constant Item_Type := Type_Named (Lower (Colon + 1 .. Lower'Last));
               begin
                  if Wanted = Any_Type then
                     return False;
                  end if;
                  Result.Of_Type := Wanted;
                  return True;
               end;
            elsif Key in "modified" | "date" | "changed" then
               return Read_Span (Lower (Colon + 1 .. Lower'Last), Result);
            elsif Key = "in" then
               if Value = "." or else Is_Whole_Path (Value) then
                  Result.Root := To_Unbounded_String (Value);
               else
                  Result.Within := To_Unbounded_String (Files.Text_Case.Fold_Case (Value));
               end if;
               return True;
            elsif Key = "is" and then Lower (Colon + 1 .. Lower'Last) in "duplicate" | "duplicates" then
               Result.Duplicates := True;
               return True;
            elsif Key = "is" and then Lower (Colon + 1 .. Lower'Last) = "empty" then
               Result.Leftover := Empty_Folder;
               return True;
            elsif Key = "is" and then Lower (Colon + 1 .. Lower'Last) = "broken" then
               Result.Leftover := Broken_Link;
               return True;
            elsif Key = "note" then
               Result.Note := To_Unbounded_String (Files.Text_Case.Fold_Case (Value));
               return True;
            elsif Key = "label" then
               Result.Label := To_Unbounded_String (Value);
               return True;
            end if;
         end;
      end if;
      if Sign > Lower'First and then Sign < Lower'Last then
         declare
            Key    : constant String := Lower (Lower'First .. Sign - 1);
            Is_Age : constant Boolean := Key in "modified" | "date" | "changed";
            Value  : Long_Long_Integer;
            Valid  : Boolean;
         begin
            if not Is_Age and then Key /= "size" then
               return False;
            end if;
            Amount (Lower (Sign + 1 .. Lower'Last), Is_Age, Value, Valid);
            if not Valid then
               return False;
            end if;
            if Is_Age then
               if Lower (Sign) = '<' then
                  Result.Newer_Than := Value;
               else
                  Result.Older_Than := Value;
               end if;
            elsif Lower (Sign) = '<' then
               Result.Max_Size := Value;
            else
               Result.Min_Size := Value;
            end if;
            return True;
         end;
      end if;
      return False;
   end Read_Term;

   Pattern_Key : constant String := "regex:";

   --  Text's next token from First on: up to a blank outside quotes, which
   --  open where it begins, after a - it begins with, or after a colon; a
   --  quote twice within them stands for itself.
   --
   --  @param Text What was typed.
   --  @param First Where to go on from; moved past the token.
   --  @param Token The token without its quotes; "" at the end.
   --  @param Start Where it begins in Text.
   --  @param Quoted Whether it is a phrase in quotes, which is no term.
   --  @param Excluded Whether a - stands before it, which Token leaves out.
   procedure Next_Token
     (Text     : String;
      First    : in out Positive;
      Token    : out Unbounded_String;
      Start    : out Positive;
      Quoted   : out Boolean;
      Excluded : out Boolean)
   is
      Inside : Boolean := False;
   begin
      Token := Null_Unbounded_String;
      Quoted := False;
      Excluded := False;
      while First <= Text'Last and then Text (First) = ' ' loop
         First := First + 1;
      end loop;
      Start := First;
      if First < Text'Last and then Text (First) = '-' and then Text (First + 1) /= ' ' then
         Excluded := True;
         First := First + 1;
      end if;
      while First <= Text'Last loop
         if Inside then
            if Text (First) /= '"' then
               Append (Token, Text (First));
            elsif First < Text'Last and then Text (First + 1) = '"' then
               Append (Token, '"');
               First := First + 1;
            else
               Inside := False;
            end if;
         elsif Text (First) = ' ' then
            exit;
         elsif Text (First) = '"'
           and then (Length (Token) = 0 or else Element (Token, Length (Token)) = ':')
         then
            Inside := True;
            Quoted := Quoted or else Length (Token) = 0;
         else
            Append (Token, Text (First));
         end if;
         First := First + 1;
      end loop;
   end Next_Token;

   function Parse (Text : String) return Terms is
      Result   : Terms;
      First    : Positive := Text'First;
      Start    : Positive;
      Token    : Unbounded_String;
      Quoted   : Boolean;
      Excluded : Boolean;

      procedure Read_Pattern (Expression : String) is
         use type Regexp.Compile_Status;
         Built : constant Guikit.Regexp_Builder.Compilation := Guikit.Regexp_Builder.Compiled (Expression);
      begin
         if Built.Status = Regexp.Compile_Ok then
            Result.Pattern := Built.Expression;
         else
            Result.Bad_Pattern := True;
         end if;
      end Read_Pattern;
   begin
      while First <= Text'Last loop
         Next_Token (Text, First, Token, Start, Quoted, Excluded);
         if not Quoted and then not Excluded and then Text'Last - Start + 1 >= Pattern_Key'Length
           and then Files.Text_Case.To_Lower_Ascii (Text (Start .. Start + Pattern_Key'Length - 1)) = Pattern_Key
         then
            --  Everything after it, blanks and quotes too.
            if Start + Pattern_Key'Length <= Text'Last then
               Read_Pattern (Text (Start + Pattern_Key'Length .. Text'Last));
            end if;
            return Result;
         elsif Length (Token) > 0
           and then (Quoted or else Excluded or else not Read_Term (To_String (Token), Result))
         then
            Result.Words.Append
              (Word'
                 (Text     => To_Unbounded_String (Files.Text_Case.Fold_Case (To_String (Token))),
                  Glob     =>
                    not Quoted and then Ada.Strings.Unbounded.Index (Token, Ada.Strings.Maps.To_Set ("*?")) > 0,
                  Excluded => Excluded));
         end if;
      end loop;
      return Result;
   end Parse;

   --  Path as in:'s value, in quotes.
   function Place_Term (Path : String) return String is
      Result : Unbounded_String := To_Unbounded_String ("in:""");
   begin
      for Item of Path loop
         if Item = '"' then
            Append (Result, '"');
         end if;
         Append (Result, Item);
      end loop;
      return To_String (Result) & """";
   end Place_Term;

   --  Typed with the ~ an in: term begins with replaced by Home.
   function At_Home (Typed : String; Home : String) return String is
      Result : Unbounded_String;
      First  : Positive := Typed'First;
      Copied : Positive := Typed'First;
      Start  : Positive;
      Token  : Unbounded_String;
      Quoted, Excluded : Boolean;
   begin
      if Home = "" or else Ada.Strings.Fixed.Index (Typed, "~") = 0 then
         return Typed;
      end if;
      while First <= Typed'Last loop
         Next_Token (Typed, First, Token, Start, Quoted, Excluded);
         exit when not Quoted
           and then Ada.Strings.Fixed.Index
             (Files.Text_Case.To_Lower_Ascii (Typed (Start .. Typed'Last)), Pattern_Key) = Start;
         declare
            Whole : constant String := To_String (Token);
         begin
            if not Quoted and then not Excluded and then Whole'Length >= 4
              and then Files.Text_Case.To_Lower_Ascii (Whole (1 .. 4)) = "in:~"
              and then (Whole'Length = 4 or else Is_Separator (Whole (5)))
            then
               Append (Result, Typed (Copied .. Start - 1) & Place_Term (Home & Whole (5 .. Whole'Last)));
               Copied := First;
            end if;
         end;
      end loop;
      return To_String (Result) & Typed (Copied .. Typed'Last);
   end At_Home;

   function Composed (Choice : Choices; Typed : String; Home : String) return String is
      Text   : constant String := (if Choice.Pattern then Typed else At_Home (Typed, Home));
      Said   : constant Terms := (if Choice.Pattern then (others => <>) else Parse (Text));
      Result : Unbounded_String;

      procedure Add (Term : String) is
      begin
         Append (Result, Term & " ");
      end Add;
   begin
      if Length (Said.Root) = 0 then
         if Choice.Place = Home_Folder and then Home /= "" then
            Add (Place_Term (Home));
         elsif Choice.Place = This_Folder and then Choice.In_Contents then
            Add ("in:.");
         end if;
      end if;
      if Said.Of_Type = Any_Type then
         case Choice.Kind is
            when Any_Type      => null;
            when Folder_Type   => Add ("type:folder");
            when File_Type     => Add ("type:file");
            when Image_Type    => Add ("type:image");
            when Audio_Type    => Add ("type:audio");
            when Video_Type    => Add ("type:video");
            when Document_Type => Add ("type:document");
            when Archive_Type  => Add ("type:archive");
         end case;
      end if;
      if not Asks_Time (Said) then
         case Choice.Age is
            when Any_Time     => null;
            when Today        => Add ("modified:today");
            when Last_7_Days  => Add ("modified<7d");
            when Last_30_Days => Add ("modified<30d");
            when Last_Year    => Add ("modified<1y");
         end case;
      end if;
      if not Asks_Size (Said) then
         case Choice.Size is
            when Any_Size    => null;
            when Over_1_MB   => Add ("size>1M");
            when Over_10_MB  => Add ("size>10M");
            when Over_100_MB => Add ("size>100M");
            when Over_1_GB   => Add ("size>1G");
         end case;
      end if;
      if Choice.Pattern and then Typed /= "" then
         return To_String (Result) & Pattern_Key & Typed;
      elsif Text = "" then
         return Ada.Strings.Fixed.Trim (To_String (Result), Ada.Strings.Right);
      end if;
      return To_String (Result) & Text;
   end Composed;

   --  Whether Text as a whole is Glob, whose * stands for any text and ?
   --  for one character.
   function Glob_Matches (Glob : String; Text : String) return Boolean is
      G : Positive := Glob'First;
      T : Positive := Text'First;
      --  The last * met and where in Text what follows it was last tried.
      Star  : Natural := 0;
      Tried : Positive := Text'First;

      procedure Skip_Character (Position : in out Positive) is
      begin
         Position := Position + 1;
         while Position <= Text'Last and then Character'Pos (Text (Position)) in 16#80# .. 16#BF# loop
            Position := Position + 1;
         end loop;
      end Skip_Character;
   begin
      while T <= Text'Last loop
         if G <= Glob'Last and then Glob (G) = '*' then
            Star := G;
            Tried := T;
            G := G + 1;
         elsif G <= Glob'Last and then Glob (G) = '?' then
            Skip_Character (T);
            G := G + 1;
         elsif G <= Glob'Last and then Glob (G) = Text (T) then
            G := G + 1;
            T := T + 1;
         elsif Star > 0 then
            Skip_Character (Tried);
            T := Tried;
            G := Star + 1;
         else
            return False;
         end if;
      end loop;
      while G <= Glob'Last and then Glob (G) = '*' loop
         G := G + 1;
      end loop;
      return G > Glob'Last;
   end Glob_Matches;

   --  Whether Text holds the expression; ^ and $ are a line's when Lines.
   function Pattern_Matches (Filter : Terms; Text : String; Lines : Boolean) return Boolean is
     (not Filter.Bad_Pattern
      and then
        (Filter.Pattern.Is_Empty
         or else Regexp.Has_Match
           (Filter.Pattern.Constant_Reference, Text,
            (Character_Mode => Regexp.UTF_8_Mode, Multiline_Anchors => Lines, others => <>))));

   --  Whether Item is found in Folded, a whole name for a glob.
   function Found (Item : Word; Folded : String) return Boolean is
     (if Item.Glob then Glob_Matches (To_String (Item.Text), Folded)
      else Ada.Strings.Fixed.Index (Folded, To_String (Item.Text)) > 0);

   function Matches_Name (Filter : Terms; Name : String; Folded : String) return Boolean is
      --  An ASCII name comes as it is: matched in place, lowered for a glob.
      Ascii : constant Boolean := Files.Text_Case.Is_Ascii (Folded);

      function Holds (Item : Word) return Boolean is
        (if not Ascii then Found (Item, Folded)
         elsif Item.Glob then Found (Item, Files.Text_Case.To_Lower_Ascii (Folded))
         else Files.Text_Case.Contains_Folded (Folded, To_String (Item.Text)));
   begin
      return (for all Item of Filter.Words => Holds (Item) /= Item.Excluded)
        and then Pattern_Matches (Filter, Name, Lines => False);
   end Matches_Name;

   function Matches_Name (Filter : Terms; Name : String) return Boolean is
     (Matches_Name
        (Filter, Name, (if Files.Text_Case.Is_Ascii (Name) then Name else Files.Text_Case.Fold_Case (Name))));

   function Name_Allows_Contents (Filter : Terms; Name : String) return Boolean is
      Folded : constant String := Files.Text_Case.Fold_Case (Name);
   begin
      return (for all Item of Filter.Words => not Item.Glob or else Found (Item, Folded) /= Item.Excluded);
   end Name_Allows_Contents;

   function Asks_Contents (Filter : Terms) return Boolean is
     (Filter.Bad_Pattern or else not Filter.Pattern.Is_Empty
      or else (for some Item of Filter.Words => not Item.Glob));

   function Passes_Place (Filter : Terms; Path : String; Below_Root : Boolean := False) return Boolean is
      --  With / between the folders, whatever the host has there.
      function Plain (Text : String) return String is
         Result : String := Text;
      begin
         for Item of Result loop
            if Is_Separator (Item) then
               Item := '/';
            end if;
         end loop;
         return Result;
      end Plain;

      Last   : Natural := Path'Last;
   begin
      if not Below_Root and then Length (Filter.Root) > 0 and then To_String (Filter.Root) /= "." then
         declare
            Whole : constant String := Plain (To_String (Filter.Root));
            Root  : constant String :=
              (if Whole (Whole'Last) = '/' then Whole else Whole & "/");
         begin
            if Path'Length <= Root'Length
              or else Plain (Path (Path'First .. Path'First + Root'Length - 1)) /= Root
            then
               return False;
            end if;
         end;
      end if;
      if Length (Filter.Within) = 0 then
         return True;
      end if;
      while Last >= Path'First and then not Is_Separator (Path (Last)) loop
         Last := Last - 1;
      end loop;
      declare
         Folder : constant String := Plain (Files.Text_Case.Fold_Case (Path (Path'First .. Last)));
         Wanted : constant String :=
           Ada.Strings.Fixed.Trim
             (Plain (To_String (Filter.Within)), Ada.Strings.Maps.To_Set ('/'), Ada.Strings.Maps.To_Set ('/'));
      begin
         return Wanted = "" or else Glob_Matches ("*/" & Wanted & "/*", Folder);
      end;
   end Passes_Place;

   function Passes
     (Filter         : Terms;
      Kind           : Item_Type;
      Size_Known     : Boolean;
      Size           : Long_Long_Integer;
      Modified_Known : Boolean;
      Modified       : Ada.Calendar.Time;
      Now            : Ada.Calendar.Time)
      return Boolean
   is
   begin
      case Filter.Of_Type is
         when Any_Type =>
            null;
         when File_Type =>
            if Kind = Folder_Type then
               return False;
            end if;
         when others =>
            if Kind /= Filter.Of_Type then
               return False;
            end if;
      end case;
      if Filter.Min_Size >= 0 or else Filter.Max_Size >= 0 then
         --  A folder has no size of its own here.
         if not Size_Known or else Kind = Folder_Type
           or else (Filter.Min_Size >= 0 and then Size <= Filter.Min_Size)
           or else (Filter.Max_Size >= 0 and then Size >= Filter.Max_Size)
         then
            return False;
         end if;
      end if;
      if Filter.From_Time /= Files.Types.Unknown_Time or else Filter.Until_Time /= Files.Types.Unknown_Time then
         if not Modified_Known
           or else (Filter.From_Time /= Files.Types.Unknown_Time and then Modified < Filter.From_Time)
           or else (Filter.Until_Time /= Files.Types.Unknown_Time and then Modified >= Filter.Until_Time)
         then
            return False;
         end if;
      end if;
      if Filter.Newer_Than >= 0 or else Filter.Older_Than >= 0 then
         if not Modified_Known then
            return False;
         end if;
         declare
            Age : constant Long_Long_Integer := Long_Long_Integer (Files.Timing.Time_Since (Now, Modified));
         begin
            if (Filter.Newer_Than >= 0 and then Age >= Filter.Newer_Than)
              or else (Filter.Older_Than >= 0 and then Age <= Filter.Older_Than)
            then
               return False;
            end if;
         end;
      end if;
      return True;
   end Passes;

end Files.Filter_Terms;
