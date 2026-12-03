separate (Name_Resolution)
   function Resolved_In_Scope
     (Name  : String;
      Unit  : String;
      Holds : not null access function (Scope, Name : String) return Boolean) return String
   is
      Dot       : constant Natural := Ada.Strings.Fixed.Index (Name, ".");
      Head      : constant String := (if Dot = 0 then Name else Name (Name'First .. Dot - 1));
      Unit_Dot  : constant Natural := Ada.Strings.Fixed.Index (Unit, ".");
      Unit_Root : constant String := (if Unit_Dot = 0 then Unit else Unit (Unit'First .. Unit_Dot - 1));
      Last      : Natural := Unit'Last;
   begin
      if Head = Unit_Root then
         return Name;
      end if;
      while Last >= Unit'First loop
         declare
            Scope : constant String := Unit (Unit'First .. Last);
         begin
            if Holds (Scope, Name) then
               return Scope & "." & Name;
            end if;
         end;
         Last := Ada.Strings.Fixed.Index (Unit (Unit'First .. Last), ".", Ada.Strings.Backward);
         exit when Last = 0;
         Last := Last - 1;
      end loop;
      return Name;
   end Resolved_In_Scope;
