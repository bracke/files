separate (Name_Resolution)
   function Used_Units
     (Toks     : Tokens.Token_List;
      Aliases  : String;
      Units    : String;
      Prefixes : Boolean := False) return String
   is
      Result   : Unbounded_String;
      --  The used packages that only lead to a unit of Units ("ada", "gnat",
      --  "ada.streams"): a later use or name may continue from them.
      Leading  : Unbounded_String;

      function Leads_To_Unit (Name : String) return Boolean is
        (Ada.Strings.Fixed.Index (ASCII.LF & Units, ASCII.LF & Name & ".") > 0);

      procedure Take (Unit : String) is
      begin
         if Has_Line (Units, Unit) then
            if not Has_Line (To_String (Result), Unit) then
               Append (Result, Unit & ASCII.LF);
            end if;
         elsif Leads_To_Unit (Unit) and then not Has_Line (To_String (Leading), Unit) then
            Append (Leading, Unit & ASCII.LF);
         end if;
      end Take;

      --  A name a use clause lists, spelled out; one "use all type" lists is
      --  a type, no package.
      procedure Used (Named : String; First : Positive; All_Type : Boolean) is
         pragma Unreferenced (First);
         Earlier : constant String := To_String (Leading);

         procedure Through_Leading (Prefix : String; Number : Positive) is
            pragma Unreferenced (Number);
         begin
            Take (Prefix & "." & Named);
         end Through_Leading;
      begin
         if All_Type then
            return;
         end if;
         Take (Spelled_Out (Named, Aliases));
         --  use Ada.Streams; use Stream_IO;
         For_Each_Line (Earlier, Through_Leading'Access);
      end Used;
   begin
      For_Each_Used_Name (Toks, Used'Access);
      return To_String (if Prefixes then Leading else Result);
   end Used_Units;
