with Ada.Containers.Indefinite_Hashed_Maps;

separate (Check_All)
   procedure Check_Job_Layer is
      --  Files.Jobs sits below the file system: it reaches File_System only
      --  through the Files.Jobs.Storage port, and nothing above it at all.
      --  An allow-list: of the Files units, a Jobs source may name only its
      --  own family, Files.IO and the leaf units every layer may use, so a
      --  new unit above Jobs is refused without being listed here. The with
      --  clauses are read as tokens in every spec, body and subunit of the
      --  family, so a new unit or a split body stays covered.
      Leaf_Units : constant String_List :=
        [To_Unbounded_String ("files"),
         To_Unbounded_String ("files.types"),
         To_Unbounded_String ("files.text_case"),
         To_Unbounded_String ("files.name_parts"),
         To_Unbounded_String ("files.text_basics"),
         To_Unbounded_String ("files.text_encoding"),
         To_Unbounded_String ("files.preference_types"),
         To_Unbounded_String ("files.ui_types"),
         To_Unbounded_String ("files.command_reasons"),
         To_Unbounded_String ("files.file_system_types"),
         To_Unbounded_String ("files.path_checks"),
         To_Unbounded_String ("files.protocol_names"),
         To_Unbounded_String ("files.hex_text"),
         To_Unbounded_String ("files.timing"),
         To_Unbounded_String ("files.environment"),
         To_Unbounded_String ("files.diagnostics"),
         To_Unbounded_String ("files.file_identities"),
         To_Unbounded_String ("files.extra_info"),
         To_Unbounded_String ("files.leaf_names"),
         To_Unbounded_String ("files.folder_tree"),
         To_Unbounded_String ("files.breadcrumbs")];

      function Starts (Text, Prefix : String) return Boolean is
        (Text'Length >= Prefix'Length and then Text (Text'First .. Text'First + Prefix'Length - 1) = Prefix);

      function Allowed (Unit : String) return Boolean is
        ((not Starts (Unit, "files.") and then Unit /= "files")
         or else Unit = "files.jobs" or else Starts (Unit, "files.jobs.")
         or else Unit = "files.io" or else Starts (Unit, "files.io.")
         or else (for some Leaf of Leaf_Units => To_String (Leaf) = Unit));

      package Unit_Maps is new Ada.Containers.Indefinite_Hashed_Maps
        (Key_Type => String, Element_Type => String, Hash => Ada.Strings.Hash, Equivalent_Keys => "=");

      --  Each library unit in src/ and the units its spec, body and subunits
      --  name in with clauses, one a line.
      Withs : Unit_Maps.Map;
      --  Each unit the jobs layer reaches, and how: "files.jobs.x -> files.io.y".
      Reached : Unit_Maps.Map;
      Queue   : Key_Sets.Set;
      Specs   : Key_Sets.Set;
      Seen    : Natural := 0;

      --  The library unit a source belongs to: its own, or for a subunit the
      --  nearest enclosing unit that has a spec.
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

      --  Note that Unit is reached by the path Via, and queue it the first time.
      procedure Reach (Unit, Via : String) is
      begin
         if not Reached.Contains (Unit) then
            Reached.Insert (Unit, Via & " -> " & Unit);
            Queue.Include (Unit);
         end if;
      end Reach;

      procedure Reach_Withs (From : String) is
         procedure One (Unit : String; Number : Positive) is
            pragma Unreferenced (Number);
         begin
            if Unit = "files" or else Starts (Unit, "files.") then
               Reach (Unit, Reached.Element (From));
            end if;
         end One;
      begin
         if Withs.Contains (From) then
            For_Each_Line (Withs.Element (From), One'Access);
         end if;
      end Reach_Withs;
   begin
      for Item of Project_Tools.Files.List_Tree (Root & "/src", "*.ads", Generated_Directories) loop
         Specs.Include (Unit_Of_File (To_String (Item)));
      end loop;
      for Item of Project_Tools.Files.List_Tree (Root & "/src", "*.ad?", Generated_Directories) loop
         declare
            Unit : constant String := Owner (Unit_Of_File (To_String (Item)));
            Text : Unbounded_String;
         begin
            for Named of Tokens.With_Units_Of (Project_Tools.Files.Read_Raw_File (To_String (Item))) loop
               Append (Text, To_String (Named) & ASCII.LF);
            end loop;
            if Withs.Contains (Unit) then
               Withs.Replace (Unit, Withs.Element (Unit) & To_String (Text));
            else
               Withs.Insert (Unit, To_String (Text));
            end if;
         end;
      end loop;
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
         if Unit = "files.jobs" or else Starts (Unit, "files.jobs.") then
            Reached.Include (Unit, Unit);
            Queue.Include (Unit);
         end if;
      end loop;
      while not Queue.Is_Empty loop
         declare
            Next : constant String := Key_Sets.Element (Queue.First);
         begin
            Queue.Delete (Next);
            if Allowed (Next) then
               Reach_Withs (Next);
            elsif Specs.Contains (Next) then
               Report ("the jobs layer reaches " & Next & ", which is neither Files.Jobs, Files.IO nor a leaf unit: "
                       & Reached.Element (Next));
            end if;
         end;
      end loop;
      if Natural (Reached.Length) < 10 then
         Report ("Check_Job_Layer's with closure reached only" & Natural'Image (Natural (Reached.Length))
                 & " units; the scan is broken");
      end if;
   end Check_Job_Layer;
