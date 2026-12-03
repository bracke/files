separate (Name_Resolution)
   function Local_Aliases (Toks : Tokens.Token_List) return String is
      use Tokens;
      Result : Unbounded_String;
   begin
      for Index in Toks.First_Index .. Toks.Last_Index - 3 loop
         if Is_Word (Toks (Index), "package") and then Toks (Index + 1).Kind = Word
           and then Is_Word (Toks (Index + 2), "renames") and then Toks (Index + 3).Kind = Word
         then
            declare
               Unit : Unbounded_String := Toks (Index + 3).Text;
               Last : Positive := Index + 3;
            begin
               while Last + 2 <= Toks.Last_Index and then Is_Symbol (Toks (Last + 1), ".")
                 and then Toks (Last + 2).Kind = Word
               loop
                  Append (Unit, "." & To_String (Toks (Last + 2).Text));
                  Last := Last + 2;
               end loop;
               Append (Result, To_String (Toks (Index + 1).Text) & "=" & To_String (Unit) & ASCII.LF);
            end;
         end if;
      end loop;
      return To_String (Result);
   end Local_Aliases;
