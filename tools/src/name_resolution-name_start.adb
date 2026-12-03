separate (Name_Resolution)
   function Name_Start (Toks : Tokens.Token_List; Last : Positive) return Positive is
      use Tokens;
      First : Positive := Last;
   begin
      while First >= Toks.First_Index + 2 and then Is_Symbol (Toks (First - 1), ".")
        and then Toks (First - 2).Kind = Word
      loop
         First := First - 2;
      end loop;
      return First;
   end Name_Start;
