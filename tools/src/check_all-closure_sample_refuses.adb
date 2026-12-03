separate (Check_All)
   function Closure_Sample_Refuses
     (Text    : String;
      Family  : String;
      Allowed : not null access function (Unit : String) return Boolean) return Boolean
   is
      Sample_Withs : Unit_Maps.Map;
      Sample_Specs : Key_Sets.Set;
      Starts       : Key_Sets.Set;
      Found        : Boolean := False;
      Count        : Natural;

      procedure Line (Item : String; Number : Positive) is
         pragma Unreferenced (Number);
         Colon : constant Natural := Ada.Strings.Fixed.Index (Item, ":");
         Unit  : constant String := Item (Item'First .. Colon - 1);
         Named : constant String := Item (Colon + 1 .. Item'Last);
      begin
         Sample_Specs.Include (Unit);
         Sample_Specs.Include (Named);
         if In_Family (Unit, Family) then
            Starts.Include (Unit);
         end if;
         if Sample_Withs.Contains (Unit) then
            Sample_Withs.Replace (Unit, Sample_Withs.Element (Unit) & Named & ASCII.LF);
         else
            Sample_Withs.Insert (Unit, Named & ASCII.LF);
         end if;
      end Line;

      procedure Note (Unit, Path : String) is
         pragma Unreferenced (Unit, Path);
      begin
         Found := True;
      end Note;
   begin
      For_Each_Line (Text, Line'Access);
      Walk_With_Closure (Sample_Withs, Sample_Specs, Starts, Allowed, Note'Access, Count);
      return Found;
   end Closure_Sample_Refuses;
