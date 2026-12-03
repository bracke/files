separate (Name_Resolution)
   procedure For_Each_Used_Name
     (Toks  : Tokens.Token_List;
      Visit : not null access procedure (Name : String; First : Positive; All_Type : Boolean))
   is
      use Tokens;
      Index : Natural := Toks.First_Index;
   begin
      while Index <= Toks.Last_Index loop
         if Is_Word (Toks (Index), "use") and then Index < Toks.Last_Index
           and then not Is_Word (Toks (Index + 1), "type")
         then
            declare
               All_Type : constant Boolean :=
                 Is_Word (Toks (Index + 1), "all") and then Word_At (Toks, Index + 2, "type");
            begin
               Index := Index + (if All_Type then 3 else 1);
               --  use A.B, C;: each name, as written.
               while Index <= Toks.Last_Index and then not Is_Symbol (Toks (Index), ";") loop
                  if Toks (Index).Kind = Word then
                     declare
                        First : constant Positive := Index;
                        Named : Unbounded_String := Toks (Index).Text;
                     begin
                        while Index + 2 <= Toks.Last_Index
                          and then Is_Symbol (Toks (Index + 1), ".")
                          and then Toks (Index + 2).Kind = Word
                        loop
                           Append (Named, "." & To_String (Toks (Index + 2).Text));
                           Index := Index + 2;
                        end loop;
                        Visit (To_String (Named), First, All_Type);
                     end;
                  end if;
                  Index := Index + 1;
               end loop;
            end;
         end if;
         Index := Index + 1;
      end loop;
   end For_Each_Used_Name;
