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

      --  A sample world the with reader must read as it reads src/: a spec,
      --  its body and a subunit, each naming a unit of its own, and another
      --  unit's spec. The subunit's and the body's withs are the spec's
      --  unit's; the subunit is no unit of its own.
      Sample_Paths : constant Project_Tools.Files.Path_List :=
        [To_Unbounded_String ("files-sample.ads"),
         To_Unbounded_String ("files-sample.adb"),
         To_Unbounded_String ("files-sample-part.adb"),
         To_Unbounded_String ("files-other.ads")];

      function Sample_Text (Path : String) return String is
        (if Path = "files-sample.ads"
         then "with Files.From_Spec;" & ASCII.LF & "package Files.Sample is end Files.Sample;"
         elsif Path = "files-sample.adb"
         then "with Files.From_Body;" & ASCII.LF & "package body Files.Sample is" & ASCII.LF
              & "   procedure Part is separate;" & ASCII.LF & "end Files.Sample;"
         elsif Path = "files-sample-part.adb"
         then "with Files.From_Subunit;" & ASCII.LF & "separate (Files.Sample)" & ASCII.LF
              & "procedure Part is begin null; end Part;"
         else "package Files.Other is end Files.Other;");

      --  Whether the reader, over the sample world, gave the sample's unit
      --  the withs of its spec, its body and its subunit, and made no unit of
      --  the subunit.
      function Reader_Holds return Boolean is
         Sample_Withs : Unit_Maps.Map;
         Sample_Specs : Key_Sets.Set;
      begin
         Read_Withs_Of (Sample_Paths, Sample_Text'Access, Sample_Withs, Sample_Specs);
         if not Sample_Withs.Contains ("files.sample") or else Sample_Withs.Contains ("files.sample.part") then
            return False;
         end if;
         declare
            Named : constant String := Ada.Characters.Handling.To_Lower (Sample_Withs.Element ("files.sample"));
         begin
            return Ada.Strings.Fixed.Index (Named, "files.from_spec") > 0
              and then Ada.Strings.Fixed.Index (Named, "files.from_body") > 0
              and then Ada.Strings.Fixed.Index (Named, "files.from_subunit") > 0
              and then Sample_Specs.Contains ("files.other")
              and then not Sample_Specs.Contains ("files.sample.part");
         end;
      end Reader_Holds;

      Withs  : Unit_Maps.Map;
      Specs  : Key_Sets.Set;
      Starts : Key_Sets.Set;
      Count  : Natural;
   begin
      Require_Tells_Apart
        (Guard, "closure sample", Samples, Refuses'Access,
         Flagged_Is => "a unit past the allow-list", Quiet_Is => "an allowed closure");
      if not Reader_Holds then
         Report (Guard & "'s with reader no longer gives a unit the withs of its body and subunits "
                 & "(sample world); the scan is broken");
      end if;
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
