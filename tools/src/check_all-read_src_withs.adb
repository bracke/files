separate (Check_All)
   procedure Read_Src_Withs (Withs : out Unit_Maps.Map; Specs : out Key_Sets.Set) is
      --  The library unit a subunit of Unit belongs to: the nearest enclosing
      --  unit that has a spec.
      function Owner (Unit : String) return String is
         Last : Natural := Unit'Last;
      begin
         loop
            if Specs.Contains (Unit (Unit'First .. Last)) then
               return Unit (Unit'First .. Last);
            end if;
            Last := Ada.Strings.Fixed.Index (Unit (Unit'First .. Last), ".", Ada.Strings.Backward);
            exit when Last = 0;
            Last := Last - 1;
         end loop;
         return Unit;
      end Owner;
   begin
      Withs.Clear;
      Specs.Clear;
      for Item of Project_Tools.Files.List_Tree (Root & "/src", "*.ads", Generated_Directories) loop
         Specs.Include (Unit_Of_File (To_String (Item)));
      end loop;
      for Item of Project_Tools.Files.List_Tree (Root & "/src", "*.ad?", Generated_Directories) loop
         declare
            Source : constant String := Project_Tools.Files.Read_Raw_File (To_String (Item));
            Parent : constant String := Tokens.Separate_Parent_Of (Source);
            --  A subunit's withs are its enclosing unit's; any other source,
            --  a main procedure with no spec included, is its own unit.
            Unit   : constant String :=
              (if Parent = "" then Unit_Of_File (To_String (Item)) else Owner (Parent));
            Text   : Unbounded_String;
         begin
            for Named of Tokens.With_Units_Of (Source) loop
               Append (Text, To_String (Named) & ASCII.LF);
            end loop;
            if Withs.Contains (Unit) then
               Withs.Replace (Unit, Withs.Element (Unit) & To_String (Text));
            else
               Withs.Insert (Unit, To_String (Text));
            end if;
         end;
      end loop;
   end Read_Src_Withs;
