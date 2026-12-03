separate (Check_All)
   procedure Check_Job_Layer is
      --  Files.Jobs sits below the file system: it reaches File_System only
      --  through the Files.Jobs.Storage port, and nothing above it at all.
      --  An allow-list: of the Files units, a Jobs source may name only its
      --  own family, Files.IO and the leaf units every layer may use, so a
      --  new unit above Jobs is refused without being listed here. The with
      --  clauses are read as tokens in every spec, body and subunit of the
      --  family, so a new unit or a split body stays covered.
      function Allowed (Unit : String) return Boolean is
        (not In_Family (Unit, "files")
         or else In_Family (Unit, "files.jobs")
         or else In_Family (Unit, "files.io")
         or else Is_Leaf_Unit (Unit));

      function Refuses (Text : String) return Boolean is
        (Closure_Sample_Refuses (Text, "files.jobs", Allowed'Access));

      LF : constant Character := ASCII.LF;

      --  What the closure walk must tell apart, checked before any source.
      Samples : constant Guard_Sample_List :=
        [Sample ("files.jobs.x:files.io.y" & LF & "files.io.y:files.model", Flagged => True),
         --  A parent's with: nothing names Files.IO itself, its child does.
         Sample ("files.jobs.x:files.io.y" & LF & "files.io:files.undo.history", Flagged => True),
         Sample ("files.jobs.x:files.io.y" & LF & "files.io:files.types", Flagged => False),
         Sample ("files.jobs.x:files.text_case", Flagged => False)];

      procedure Report_Reached (Unit, Path : String) is
      begin
         Report ("the jobs layer reaches " & Unit & ", which is neither Files.Jobs, Files.IO nor a leaf unit: "
                 & Path);
      end Report_Reached;

      Withs  : Unit_Maps.Map;
      Specs  : Key_Sets.Set;
      Starts : Key_Sets.Set;
      Seen   : Natural := 0;
      Count  : Natural;
   begin
      Require_Tells_Apart
        ("Check_Job_Layer", "closure sample", Samples, Refuses'Access,
         Flagged_Is => "a unit past the allow-list", Quiet_Is => "an allowed closure");
      Read_Src_Withs (Withs, Specs);
      for Pattern of String_List'[To_Unbounded_String ("files-jobs.ad?"), To_Unbounded_String ("files-jobs-*.ad?")]
      loop
         for Item of Project_Tools.Files.List_Tree (Root & "/src", To_String (Pattern), Generated_Directories) loop
            Seen := Seen + 1;
            for Unit of Tokens.With_Units_Of (Project_Tools.Files.Read_Raw_File (To_String (Item))) loop
               if not Allowed (To_String (Unit)) then
                  Report
                    (To_String (Item) & ": the jobs layer names " & To_String (Unit)
                     & ", which is neither Files.Jobs, Files.IO nor a leaf unit");
               end if;
            end loop;
         end loop;
      end loop;
      --  No source found would make the guard pass vacuously.
      if Seen = 0 then
         Report ("Check_Job_Layer found no Files.Jobs source under " & Root & "/src");
      end if;
      --  What the family names may not reach past it either: Files.IO or a
      --  leaf unit naming File_System would carry the jobs layer up with it.
      --  The with closure from the family is walked, and a unit past the
      --  allow-list it reaches is reported with the path that reaches it.
      for Unit of Specs loop
         if In_Family (Unit, "files.jobs") then
            Starts.Include (Unit);
         end if;
      end loop;
      Walk_With_Closure (Withs, Specs, Starts, Allowed'Access, Report_Reached'Access, Count);
      if Count < 10 then
         Report ("Check_Job_Layer's with closure reached only" & Natural'Image (Count) & " units; the scan is broken");
      end if;
   end Check_Job_Layer;
