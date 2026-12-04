separate (Check_All)
   procedure Scan_User_Text
     (Text  : String;
      Found : not null access procedure (Line : Positive; Literal : String))
   is
      use Tokens;

      Toks  : constant Token_List := Tokens_Of (Text, Preserve_Case => True);
      Index : Positive := Toks.First_Index;

      --  Whether Toks (At_Index) is a string literal (not a character one).
      function Is_String_Literal (At_Index : Positive) return Boolean is
        (At_Index <= Toks.Last_Index
         and then Toks (At_Index).Kind = Literal
         and then not Toks (At_Index).Is_Character);
   begin
      --  Comments are no tokens: their prose may quote phrases that are
      --  documentation, not hard-coded user-visible string literals.
      while Index <= Toks.Last_Index loop
         if Diagnostic_Pragma_Length (Toks, Index) > 0 then
            Index := Statement_End (Toks, Index) + 1;
         elsif Is_String_Literal (Index) then
            --  A run of literals joined by "&" is one text: split in two,
            --  "Delete" & " file" is the phrase it spells, not two words.
            declare
               Joined : Unbounded_String := Toks (Index).Text;
               Line   : constant Positive := Toks (Index).Line;
               Last   : Positive := Index;
            begin
               while Last + 2 <= Toks.Last_Index
                 and then Symbol_At (Toks, Last + 1, "&")
                 and then Is_String_Literal (Last + 2)
               loop
                  Append (Joined, Toks (Last + 2).Text);
                  Last := Last + 2;
               end loop;
               if Looks_Like_User_Text (To_String (Joined)) then
                  Found (Line, To_String (Joined));
               end if;
               Index := Last + 1;
            end;
         else
            Index := Index + 1;
         end if;
      end loop;
   end Scan_User_Text;
