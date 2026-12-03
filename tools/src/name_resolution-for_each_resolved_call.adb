with Ada.Containers.Indefinite_Hashed_Maps;

separate (Name_Resolution)
   procedure For_Each_Resolved_Call
     (Toks    : Tokens.Token_List;
      Aliases : String;
      Units   : String;
      Visit   : not null access procedure (Name : String; Next : Positive))
   is
      use Tokens;

      package Name_Maps is new Ada.Containers.Indefinite_Hashed_Maps
        (Key_Type => String, Element_Type => String, Hash => Ada.Strings.Hash, Equivalent_Keys => "=");

      --  Each subprogram this source renames from a name, and that name's
      --  spellings, one a line.
      Renamed : Name_Maps.Map;

      procedure Note (Name : String; Next : Positive) is
         First : constant Positive := Name_Start (Toks, Next - 1);
         Depth : Natural := 0;
      begin
         Visit (Name, Next);
         --  "function Make (...) return Boolean renames Hostkit.Fs.Create_Link;"
         if First > Toks.First_Index and then Is_Word (Toks (First - 1), "renames") then
            --  Back to the renaming's own name, past its parameter list
            --  (whose ';' end no statement).
            for Back in reverse Toks.First_Index .. First - 1 loop
               if Is_Symbol (Toks (Back), ")") then
                  Depth := Depth + 1;
               elsif Is_Symbol (Toks (Back), "(") and then Depth > 0 then
                  Depth := Depth - 1;
               end if;
               exit when Depth = 0 and then Is_Symbol (Toks (Back), ";");
               if Depth = 0
                 and then (Is_Word (Toks (Back), "function") or else Is_Word (Toks (Back), "procedure"))
                 and then Back < Toks.Last_Index and then Toks (Back + 1).Kind = Word
               then
                  declare
                     Own : constant String := To_String (Toks (Back + 1).Text);
                  begin
                     if not Renamed.Contains (Own) then
                        Renamed.Insert (Own, Name & ASCII.LF);
                     elsif not Has_Line (Renamed.Element (Own), Name) then
                        Renamed.Replace (Own, Renamed.Element (Own) & Name & ASCII.LF);
                     end if;
                  end;
                  exit;
               end if;
            end loop;
         end if;
      end Note;
   begin
      For_Each_Resolved_Name (Toks, Aliases & ASCII.LF & Local_Aliases (Toks), Units, Note'Access);
      for Index in Toks.First_Index .. Toks.Last_Index loop
         if Toks (Index).Kind = Word and then Renamed.Contains (To_String (Toks (Index).Text))
           and then not (Word_At (Toks, Index - 1, "function") or else Word_At (Toks, Index - 1, "procedure")
                         or else Symbol_At (Toks, Index - 1, "."))
         then
            declare
               procedure Again (Name : String; Number : Positive) is
                  pragma Unreferenced (Number);
               begin
                  Visit (Name, Index + 1);
               end Again;
            begin
               For_Each_Line (Renamed.Element (To_String (Toks (Index).Text)), Again'Access);
            end;
         end if;
      end loop;
   end For_Each_Resolved_Call;
