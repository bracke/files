with Regexp;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;

with Files.Text_Case;
with Files.Text_Encoding;

package body Files.Filter_Terms.Contents is

   use Ada.Strings.Unbounded;
   use type Regexp.Match_Status;

   LF : constant String := [1 => ASCII.LF];

   --  Text's bytes kept before and after what was found, of its line.
   Kept_Before : constant := 40;
   Kept_After  : constant := 160;

   --  The most bytes kept of what was found: an expression may match a line
   --  of any length.
   Kept_Match  : constant := 256;

   function Start (Filter : Terms) return Scan is
   begin
      return State : Scan do
         State.Filter := Filter;
         for Item of Filter.Words loop
            State.Seen.Append (False);
         end loop;
      end return;
   end Start;

   --  Text folded line by line: its lines stay where they are, and one in
   --  ASCII costs no Unicode folding though another is not.
   function Folded_Lines (Text : String) return String is
      Result : Unbounded_String;
      First  : Positive := Text'First;
   begin
      if Files.Text_Case.Is_Ascii (Text) then
         return Files.Text_Case.To_Lower_Ascii (Text);
      end if;
      while First <= Text'Last loop
         declare
            Stop : constant Natural := Ada.Strings.Fixed.Index (Text (First .. Text'Last), LF);
            Last : constant Natural := (if Stop = 0 then Text'Last else Stop);
         begin
            Append (Result, Files.Text_Case.Fold_Case (Text (First .. Last)));
            First := Last + 1;
         end;
      end loop;
      return To_String (Result);
   end Folded_Lines;

   --  The bytes of the line of Text that Position is in, without its end.
   procedure Line_Around (Text : String; Position : Positive; First : out Positive; Last : out Natural) is
      Before : constant Natural :=
        Ada.Strings.Fixed.Index (Text (Text'First .. Position - 1), LF, Ada.Strings.Backward);
      After  : constant Natural := Ada.Strings.Fixed.Index (Text (Position .. Text'Last), LF);
   begin
      First := (if Before = 0 then Text'First else Before + 1);
      Last := (if After = 0 then Text'Last else After - 1);
   end Line_Around;

   --  Whether Text (First .. Last) begins and ends with whole characters.
   function Is_Whole (Text : String; First : Positive; Last : Natural) return Boolean is
     (First in Text'Range and then Last in First .. Text'Last
      and then not Files.Text_Encoding.Is_Continuation_Byte (Text (First))
      and then (Last = Text'Last or else not Files.Text_Encoding.Is_Continuation_Byte (Text (Last + 1))));

   --  What Line says around First .. Last, cut between words where it is
   --  long, on one line and with nothing but text in it.
   function Around (Line : String; First : Positive; Last : Natural) return String is
      From : Positive := Line'First;
      To   : Natural := Line'Last;
   begin
      if First - Line'First > Kept_Before then
         From := First - Kept_Before;
         declare
            Gap : constant Natural := Ada.Strings.Fixed.Index (Line (From .. First - 1), " ");
         begin
            if Gap > 0 then
               From := Gap + 1;
            end if;
         end;
         while From < First and then Files.Text_Encoding.Is_Continuation_Byte (Line (From)) loop
            From := From + 1;
         end loop;
      end if;
      if Line'Last - Last > Kept_After then
         To := Last + Kept_After;
         while To > Last and then Files.Text_Encoding.Is_Continuation_Byte (Line (To + 1)) loop
            To := To - 1;
         end loop;
      end if;
      declare
         Shown : String := Line (From .. To);
         Dots  : constant String := Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#A6#);
      begin
         for Char of Shown loop
            if Character'Pos (Char) < 32 or else Character'Pos (Char) = 127 then
               Char := ' ';
            end if;
         end loop;
         return
           (if From > Line'First then Dots else "")
           & Ada.Strings.Fixed.Trim (Shown, Ada.Strings.Both)
           & (if To < Line'Last then Dots else "");
      end;
   end Around;

   procedure Add (State : in out Scan; Text : String; Page : Natural := 0) is
      --  Where the first thing found is, in Text; Length bytes long.
      Found_At : Natural := 0;
      Length   : Natural := 0;

      procedure Look_For_Words is
         Folded : constant String := Folded_Lines (Text);
         First  : Natural := 0;
         Word   : Natural := 0;
      begin
         for Index in 1 .. State.Filter.Words.Last_Index loop
            if not State.Seen (Index) and then not State.Filter.Words (Index).Glob then
               declare
                  At_Byte : constant Natural :=
                    Ada.Strings.Fixed.Index (Folded, To_String (State.Filter.Words (Index).Text));
               begin
                  if At_Byte > 0 then
                     State.Seen.Replace_Element (Index, True);
                     if not State.Filter.Words (Index).Excluded and then (First = 0 or else At_Byte < First) then
                        First := At_Byte;
                        Word := Index;
                     end if;
                  end if;
               end;
            end if;
         end loop;
         if First = 0 or else State.Place.Number > 0 then
            return;
         end if;
         --  The same line of the text itself: as many line ends before it.
         --  Folding may have changed the line's length; then the word's place
         --  in it is worked out from how far along the line it was.
         declare
            Line_Ends : constant Natural := Ada.Strings.Fixed.Count (Folded (Folded'First .. First - 1), LF);
            Start_Of  : Positive := Text'First;
            Fold_From : Positive;
            Fold_To   : Natural;
            Line_First : Positive;
            Line_Last  : Natural;
         begin
            for Unused in 1 .. Line_Ends loop
               Start_Of := Ada.Strings.Fixed.Index (Text (Start_Of .. Text'Last), LF) + 1;
            end loop;
            Line_Around (Folded, First, Fold_From, Fold_To);
            Line_Around (Text, Start_Of, Line_First, Line_Last);
            Length := Ada.Strings.Unbounded.Length (State.Filter.Words (Word).Text);
            if Line_Last - Line_First = Fold_To - Fold_From then
               Found_At := Line_First + (First - Fold_From);
            else
               Found_At :=
                 Line_First + Natural
                   (Long_Long_Integer (First - Fold_From) * Long_Long_Integer (Natural'Max (0, Line_Last - Line_First))
                    / Long_Long_Integer (Natural'Max (1, Fold_To - Fold_From + 1)));
               while Found_At > Line_First and then Files.Text_Encoding.Is_Continuation_Byte (Text (Found_At)) loop
                  Found_At := Found_At - 1;
               end loop;
               --  Not where the word begins and ends to the byte.
               Length := 0;
               State.Place.Match := State.Filter.Words (Word).Text;
            end if;
         end;
      end Look_For_Words;

      procedure Look_For_Pattern is
         --  The expression's first match in Text (First .. Last).
         function Match_In (First : Positive; Last : Natural) return Regexp.Match_Result is
           (Regexp.Find_First
              (State.Filter.Pattern.Constant_Reference, Text (First .. Last),
               (Character_Mode => Regexp.UTF_8_Mode, Multiline_Anchors => True, others => <>)));

         procedure Note (Match : Regexp.Match_Result; First : Positive; Last : Natural) is
         begin
            State.Pattern_Seen := True;
            if State.Place.Number = 0 and then Last >= First then
               Found_At := Natural'Min (Last, First + Match.First - 1);
               Length := Natural'Max (0, Natural'Min (Last, First + Match.Last - 1) - Found_At + 1);
            end if;
         end Note;

         Whole : constant Regexp.Match_Result := Match_In (Text'First, Text'Last);
         First : Positive := Text'First;
      begin
         if Whole.Status = Regexp.Match_Ok then
            Note (Whole, Text'First, Text'Last);
         elsif Whole.Status = Regexp.Match_Limit_Exceeded then
            --  Too much to try over all of it at once: line by line, each
            --  with steps of its own. A line that takes too many ends it.
            while First <= Text'Last loop
               declare
                  Stop  : constant Natural := Ada.Strings.Fixed.Index (Text (First .. Text'Last), LF);
                  Last  : constant Natural := (if Stop = 0 then Text'Last else Stop - 1);
                  Match : constant Regexp.Match_Result := Match_In (First, Last);
               begin
                  if Match.Status = Regexp.Match_Ok then
                     Note (Match, First, Last);
                     return;
                  elsif Match.Status = Regexp.Match_Limit_Exceeded then
                     State.Cut_Short := True;
                     return;
                  end if;
                  First := Last + 2;
               end;
            end loop;
         end if;
      end Look_For_Pattern;
   begin
      if (for some Item of State.Filter.Words => not Item.Glob) then
         Look_For_Words;
      end if;
      if not State.Pattern_Seen and then not State.Filter.Bad_Pattern and then not State.Filter.Pattern.Is_Empty then
         Look_For_Pattern;
      end if;
      if Found_At > 0 then
         declare
            Line_First : Positive;
            Line_Last  : Natural;
            Last       : Natural;
         begin
            Line_Around (Text, Found_At, Line_First, Line_Last);
            Last := Natural'Min (Line_Last, Found_At + Length - 1);
            State.Place.On_Page := Page > 0;
            State.Place.Number :=
              (if Page > 0 then Page
               else State.Lines + 1 + Ada.Strings.Fixed.Count (Text (Text'First .. Found_At - 1), LF));
            if Length > 0 and then Is_Whole (Text (Line_First .. Line_Last), Found_At, Last) then
               if Last - Found_At >= Kept_Match then
                  Last := Found_At + Kept_Match - 1;
                  while Files.Text_Encoding.Is_Continuation_Byte (Text (Last + 1)) loop
                     Last := Last - 1;
                  end loop;
               end if;
               State.Place.Match := To_Unbounded_String (Text (Found_At .. Last));
            end if;
            if Line_Last >= Line_First then
               State.Place.Around := To_Unbounded_String (Around (Text (Line_First .. Line_Last), Found_At, Found_At));
            end if;
         end;
      end if;
      State.Lines := State.Lines + Ada.Strings.Fixed.Count (Text, LF);
   end Add;

   --  Whether the words that must be there, and the expression, were seen.
   function Has_All (State : Scan) return Boolean is
     (not State.Filter.Bad_Pattern
      and then (State.Pattern_Seen or else State.Filter.Pattern.Is_Empty)
      and then
        (for all Index in 1 .. State.Filter.Words.Last_Index =>
           State.Seen (Index) or else State.Filter.Words (Index).Glob or else State.Filter.Words (Index).Excluded));

   function Has_Excluded (State : Scan) return Boolean is
     (for some Index in 1 .. State.Filter.Words.Last_Index =>
        State.Seen (Index) and then State.Filter.Words (Index).Excluded);

   function Is_Decided (State : Scan) return Boolean is
     (State.Filter.Bad_Pattern or else Has_Excluded (State)
      or else
        (Has_All (State)
         and then (for all Item of State.Filter.Words => Item.Glob or else not Item.Excluded)));

   function Matches (State : Scan) return Boolean is
     (Has_All (State) and then not Has_Excluded (State));

   function Is_Unsure (State : Scan) return Boolean is
     (State.Cut_Short and then not State.Pattern_Seen and then not Has_Excluded (State)
      and then
        (for all Index in 1 .. State.Filter.Words.Last_Index =>
           State.Seen (Index) or else State.Filter.Words (Index).Glob or else State.Filter.Words (Index).Excluded));

   function Place_Of (State : Scan) return Files.Types.Text_Place is (State.Place);

end Files.Filter_Terms.Contents;
