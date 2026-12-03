separate (Check_All)
   procedure Check_File_System_Closure is
      --  Files.File_System takes the classification it maps items by
      --  (Files.File_Types.Classification), never the settings, and sits
      --  below everything but the jobs layer, the streams and the leaves: an
      --  allow-list of what the units its specs, bodies and subunits reach,
      --  however indirectly, may be (a unit reached brings its parents in
      --  too). Anything else -- Files.Settings, the undo history, the model,
      --  a new unit above it -- is refused with the chain that reaches it.
      function Allowed (Unit : String) return Boolean is
        (not In_Family (Unit, "files")
         or else In_Family (Unit, "files.file_system")
         or else In_Family (Unit, "files.jobs")
         or else In_Family (Unit, "files.io")
         or else In_Family (Unit, "files.images")
         or else Unit in "files.items" | "files.item_lists" | "files.file_types" | "files.paste"
         or else Is_Leaf_Unit (Unit));

      function Refuses (Text : String) return Boolean is
        (Closure_Sample_Refuses (Text, "files.file_system", Allowed'Access));

      LF : constant Character := ASCII.LF;

      --  What the closure walk must tell apart, checked before any source.
      Samples : constant Guard_Sample_List :=
        [Sample ("files.file_system.x:files.settings", Flagged => True),
         --  Through a helper: Items naming the undo history.
         Sample ("files.file_system:files.items" & LF & "files.items:files.undo.history", Flagged => True),
         --  Through a parent: nothing names Files.IO, its child does.
         Sample ("files.file_system:files.io.y" & LF & "files.io:files.folder_size", Flagged => True),
         Sample ("files.file_system:files.jobs.context" & LF & "files.jobs.context:files.io.y"
                 & LF & "files.io.y:files.types", Flagged => False)];

      procedure Report_Reached (Unit, Path : String) is
      begin
         Report ("Files.File_System reaches " & Unit & ", which is past what the file system may use: " & Path);
      end Report_Reached;

      Withs  : Unit_Maps.Map;
      Specs  : Key_Sets.Set;
      Starts : Key_Sets.Set;
      Count  : Natural;
   begin
      Require_Tells_Apart
        ("Check_File_System_Closure", "closure sample", Samples, Refuses'Access,
         Flagged_Is => "a unit past the allow-list", Quiet_Is => "an allowed closure");
      Read_Src_Withs (Withs, Specs);
      for Unit of Specs loop
         if In_Family (Unit, "files.file_system") then
            Starts.Include (Unit);
         end if;
      end loop;
      if Starts.Is_Empty then
         Report ("Check_File_System_Closure found no Files.File_System source under " & Root & "/src");
      end if;
      Walk_With_Closure (Withs, Specs, Starts, Allowed'Access, Report_Reached'Access, Count);
      --  The closure is some forty units today; far fewer means the with
      --  scan read nothing and the guard would pass for nothing.
      if Count < 25 then
         Report ("Check_File_System_Closure's with closure reached only" & Natural'Image (Count)
                 & " units; the scan is broken");
      end if;
   end Check_File_System_Closure;
