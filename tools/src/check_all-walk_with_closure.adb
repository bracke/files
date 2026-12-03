separate (Check_All)
   procedure Walk_With_Closure
     (With_Map        : Unit_Maps.Map;
      Units_With_Spec : Key_Sets.Set;
      Starts          : Key_Sets.Set;
      Allowed         : not null access function (Unit : String) return Boolean;
      Refused         : not null access procedure (Unit, Path : String);
      Count           : out Natural)
   is
      --  Each unit reached, and how: "files.jobs.x -> files.io.y".
      Reached : Unit_Maps.Map;
      Queue   : Key_Sets.Set;

      --  Note that Unit is reached by the path Via, queue it the first time,
      --  and reach each of its parents through it.
      procedure Reach (Unit, Via : String) is
      begin
         if not Reached.Contains (Unit) then
            Reached.Insert (Unit, (if Via = "" then Unit else Via & " -> " & Unit));
            Queue.Include (Unit);
            declare
               Dot : constant Natural := Ada.Strings.Fixed.Index (Unit, ".", Ada.Strings.Backward);
            begin
               if Dot > 0 then
                  Reach (Unit (Unit'First .. Dot - 1), Reached.Element (Unit));
               end if;
            end;
         end if;
      end Reach;

      procedure Reach_Withs (From : String) is
         procedure One (Unit : String; Number : Positive) is
            pragma Unreferenced (Number);
         begin
            if In_Family (Unit, "files") then
               Reach (Unit, Reached.Element (From));
            end if;
         end One;
      begin
         if With_Map.Contains (From) then
            For_Each_Line (With_Map.Element (From), One'Access);
         end if;
      end Reach_Withs;
   begin
      for Unit of Starts loop
         Reach (Unit, "");
      end loop;
      while not Queue.Is_Empty loop
         declare
            Next : constant String := Key_Sets.Element (Queue.First);
         begin
            Queue.Delete (Next);
            if Allowed (Next) then
               Reach_Withs (Next);
            elsif Units_With_Spec.Contains (Next) then
               Refused (Next, Reached.Element (Next));
            end if;
         end;
      end loop;
      Count := Natural (Reached.Length);
   end Walk_With_Closure;
