separate (Check_All)
   procedure Check_Layer_Closure
     (Guard   : String;
      Family  : String;
      Layer   : String;
      Past    : String;
      Allowed : not null access function (Unit : String) return Boolean;
      Samples : Guard_Sample_List;
      Floor   : Natural)
   is
      function Refuses (Text : String) return Boolean is (Closure_Sample_Refuses (Text, Family, Allowed));

      procedure Report_Reached (Unit, Path : String) is
      begin
         Report (Layer & " reaches " & Unit & ", which is " & Past & ": " & Path);
      end Report_Reached;

      Withs  : Unit_Maps.Map;
      Specs  : Key_Sets.Set;
      Starts : Key_Sets.Set;
      Count  : Natural;
   begin
      Require_Tells_Apart
        (Guard, "closure sample", Samples, Refuses'Access,
         Flagged_Is => "a unit past the allow-list", Quiet_Is => "an allowed closure");
      Read_Src_Withs (Withs, Specs);
      for Unit of Specs loop
         if In_Family (Unit, Family) then
            Starts.Include (Unit);
         end if;
      end loop;
      if Starts.Is_Empty then
         Report (Guard & " found no " & Family & " source under " & Root & "/src");
      end if;
      --  A unit the family names directly is reached first, so it is
      --  reported once, with the one-step path that names it.
      Walk_With_Closure (Withs, Specs, Starts, Allowed, Report_Reached'Access, Count);
      if Count < Floor then
         Report (Guard & "'s with closure reached only" & Natural'Image (Count) & " units; the scan is broken");
      end if;
   end Check_Layer_Closure;
