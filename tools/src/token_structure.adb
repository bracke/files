with Name_Resolution;

package body Token_Structure is
   use Tokens;
   use Name_Resolution;

   function Opens_Subprogram_Body (Toks : Token_List; From : Positive) return Boolean is
      Depth : Integer := 0;
   begin
      for Index in From + 1 .. Toks.Last_Index loop
         if Is_Symbol (Toks (Index), "(") then
            Depth := Depth + 1;
         elsif Is_Symbol (Toks (Index), ")") then
            Depth := Depth - 1;
            if Depth < 0 then
               return False;
            end if;
         elsif Depth = 0 and then (Is_Symbol (Toks (Index), ";") or else Is_Word (Toks (Index), "renames")) then
            return False;
         elsif Depth = 0 and then Is_Word (Toks (Index), "is") then
            return not (Word_At (Toks, Index + 1, "new")
                        or else Word_At (Toks, Index + 1, "separate")
                        or else Word_At (Toks, Index + 1, "abstract")
                        or else Word_At (Toks, Index + 1, "null")
                        or else Symbol_At (Toks, Index + 1, "(")
                        or else Symbol_At (Toks, Index + 1, "[")
                        or else Symbol_At (Toks, Index + 1, "<"));
         end if;
      end loop;
      return False;
   end Opens_Subprogram_Body;

   function Opens_Program_Unit (Toks : Token_List; From : Positive) return Boolean is
      Depth : Integer := 0;
   begin
      for Index in From + 1 .. Toks.Last_Index loop
         if Is_Symbol (Toks (Index), "(") then
            Depth := Depth + 1;
         elsif Is_Symbol (Toks (Index), ")") then
            Depth := Depth - 1;
         elsif Depth = 0 and then (Is_Symbol (Toks (Index), ";") or else Is_Word (Toks (Index), "renames")) then
            return False;
         elsif Depth = 0 and then Is_Word (Toks (Index), "is") then
            return not Word_At (Toks, Index + 1, "separate")
              and then not (Is_Word (Toks (From), "package") and then Word_At (Toks, Index + 1, "new"));
         end if;
      end loop;
      return False;
   end Opens_Program_Unit;

   function Statement_End (Toks : Token_List; From : Positive) return Positive is
      Depth : Integer := 0;
      Next  : Positive := From;
   begin
      while Next <= Toks.Last_Index loop
         if Is_Symbol (Toks (Next), "(") then
            Depth := Depth + 1;
         elsif Is_Symbol (Toks (Next), ")") then
            Depth := Depth - 1;
         elsif Depth = 0 and then Is_Symbol (Toks (Next), ";") then
            return Next;
         end if;
         Next := Next + 1;
      end loop;
      return Next;
   end Statement_End;

   function Group_Arguments (Toks : Token_List; Open : Positive) return Positive is
      Depth : Natural := 0;
      Count : Positive := 1;
   begin
      for Index in Open .. Toks.Last_Index loop
         if Is_Symbol (Toks (Index), "(") or else Is_Symbol (Toks (Index), "[") then
            Depth := Depth + 1;
         elsif Is_Symbol (Toks (Index), ")") or else Is_Symbol (Toks (Index), "]") then
            Depth := Depth - 1;
            exit when Depth = 0;
         elsif Depth = 1 and then Is_Symbol (Toks (Index), ",") then
            Count := Count + 1;
         end if;
      end loop;
      return Count;
   end Group_Arguments;

end Token_Structure;
