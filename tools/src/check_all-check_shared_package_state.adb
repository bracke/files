separate (Check_All)
   procedure Check_Shared_Package_State is
      package Name_Sets is new Ada.Containers.Indefinite_Hashed_Sets
        (Element_Type => String, Hash => Ada.Strings.Hash, Equivalent_Elements => "=");
      Checked : Name_Sets.Set;
      --  How many Background_Slots instances the walk below found.
      Instances : Natural := 0;

      --  Test seams a worker task reads but only the suite sets, and only
      --  while no worker runs: "file: name".
      Suite_Set_Hooks : constant Name_Sets.Set :=
        Name_Sets.To_Set ("files-io-fs_primitives.ads: refuse_lookup");

      --  Each object Text declares at a package's own level -- in the
      --  declarative part of a package, nested ones too, not of a
      --  subprogram, task, protected object or record -- that is no
      --  constant, exception or renaming, passed to Found: its names as
      --  written ("A, B") and its line. Read as tokens, so a declaration
      --  over several lines or at any indentation is seen.
      procedure Package_Objects
        (Text  : String;
         Found : not null access procedure (Names : String; Line : Positive))
      is
         use Tokens;
         Toks : constant Token_List := Tokens_Of (Text);

         type Scope_Kind is (Package_Scope, Other_Scope);
         type Scope is record
            Kind  : Scope_Kind;
            Begun : Boolean := False;
         end record;
         package Scope_Vectors is new Ada.Containers.Vectors (Positive, Scope);
         Stack : Scope_Vectors.Vector;
         Depth : Natural := 0;
         --  The kind of the body whose "is" is awaited: a package, or another
         --  body (subprogram, task, protected, entry); none outside one.
         Awaited    : Boolean := False;
         Awaited_Is : Scope_Kind := Other_Scope;

         function At_Package_Level return Boolean is
           (not Stack.Is_Empty and then Stack.Last_Element.Kind = Package_Scope
            and then not Stack.Last_Element.Begun);

         --  Whether the "is" at Index opens a body rather than ending a
         --  declaration ("is new", "is separate", "is abstract", "is null",
         --  "is <>", an expression function's "is (").
         function Opens_Body (Index : Positive) return Boolean is
           (not (Word_At (Toks, Index + 1, "new") or else Word_At (Toks, Index + 1, "separate")
                 or else Word_At (Toks, Index + 1, "abstract") or else Word_At (Toks, Index + 1, "null")
                 or else Symbol_At (Toks, Index + 1, "<>") or else Symbol_At (Toks, Index + 1, "(")
                 or else Symbol_At (Toks, Index + 1, "<")));

         Index : Positive := 1;
      begin
         while Index <= Toks.Last_Index loop
            if Symbol_At (Toks, Index, "(") then
               Depth := Depth + 1;
            elsif Symbol_At (Toks, Index, ")") then
               Depth := (if Depth > 0 then Depth - 1 else 0);
            elsif Depth > 0 then
               null;
            elsif Word_At (Toks, Index, "package") and then not Word_At (Toks, Index - 1, "with")
              and then not Word_At (Toks, Index - 1, "use")
            then
               Awaited := True;
               Awaited_Is := Package_Scope;
            elsif (Word_At (Toks, Index, "procedure") or else Word_At (Toks, Index, "function")
                   or else Word_At (Toks, Index, "task") or else Word_At (Toks, Index, "protected")
                   or else Word_At (Toks, Index, "entry"))
              and then not Word_At (Toks, Index - 1, "with") and then not Symbol_At (Toks, Index - 1, "access")
              and then not Word_At (Toks, Index - 1, "access")
            then
               Awaited := True;
               Awaited_Is := Other_Scope;
            elsif Symbol_At (Toks, Index, ";") then
               Awaited := False;
            elsif Word_At (Toks, Index, "is") and then Awaited then
               Awaited := False;
               if Opens_Body (Index) then
                  Stack.Append (Scope'(Kind => Awaited_Is, Begun => False));
               end if;
            elsif Word_At (Toks, Index, "renames") then
               Awaited := False;
            elsif Word_At (Toks, Index, "declare") then
               Stack.Append (Scope'(Kind => Other_Scope, Begun => False));
            elsif Word_At (Toks, Index, "begin") then
               if not Stack.Is_Empty and then not Stack.Last_Element.Begun then
                  Stack.Replace_Element (Stack.Last_Index, (Kind => Stack.Last_Element.Kind, Begun => True));
               else
                  Stack.Append (Scope'(Kind => Other_Scope, Begun => True));
               end if;
            elsif (Word_At (Toks, Index, "record") and then not Word_At (Toks, Index - 1, "null")
                   and then not Word_At (Toks, Index - 1, "end"))
              or else ((Word_At (Toks, Index, "if") or else Word_At (Toks, Index, "case")
                        or else Word_At (Toks, Index, "loop") or else Word_At (Toks, Index, "select")
                        or else Word_At (Toks, Index, "do"))
                       and then not Word_At (Toks, Index - 1, "end"))
            then
               Stack.Append (Scope'(Kind => Other_Scope, Begun => True));
            elsif Word_At (Toks, Index, "end") then
               if not Stack.Is_Empty then
                  Stack.Delete_Last;
               end if;
            elsif At_Package_Level and then Toks (Index).Kind = Word
              and then (Symbol_At (Toks, Index - 1, ";") or else Word_At (Toks, Index - 1, "is")
                        or else Word_At (Toks, Index - 1, "private"))
            then
               --  A declaration's start: names, a colon, and what it is.
               declare
                  Here  : Positive := Index;
                  Names : Unbounded_String := Toks (Index).Text;
               begin
                  while Symbol_At (Toks, Here + 1, ",") and then Here + 2 <= Toks.Last_Index
                    and then Toks (Here + 2).Kind = Word
                  loop
                     Append (Names, ", " & To_String (Toks (Here + 2).Text));
                     Here := Here + 2;
                  end loop;
                  if Symbol_At (Toks, Here + 1, ":")
                    and then not (Word_At (Toks, Here + 2, "constant") or else Word_At (Toks, Here + 2, "exception")
                                  or else (Word_At (Toks, Here + 2, "aliased")
                                           and then Word_At (Toks, Here + 3, "constant")))
                  then
                     declare
                        Last    : Positive := Here + 2;
                        Renamed : Boolean := False;
                        Level   : Natural := 0;
                     begin
                        while Last <= Toks.Last_Index and then not (Level = 0 and then Symbol_At (Toks, Last, ";")) loop
                           if Symbol_At (Toks, Last, "(") then
                              Level := Level + 1;
                           elsif Symbol_At (Toks, Last, ")") then
                              Level := (if Level > 0 then Level - 1 else 0);
                           elsif Level = 0 and then Word_At (Toks, Last, "renames") then
                              Renamed := True;
                           end if;
                           Last := Last + 1;
                        end loop;
                        if not Renamed then
                           Found (To_String (Names), Toks (Index).Line);
                        end if;
                        Index := Last;
                     end;
                  end if;
               end;
            end if;
            Index := Index + 1;
         end loop;
      end Package_Objects;

      procedure Check (Path : String) is
         Raw : constant String := To_String (Project_Tools.Text.Read_Text_File (Path));

         procedure Found (Names : String; Line : Positive) is
         begin
            if not Suite_Set_Hooks.Contains (Ada.Directories.Simple_Name (Path) & ": " & Names) then
               Report (Path & ":" & Ada.Strings.Fixed.Trim (Positive'Image (Line), Ada.Strings.Left)
                       & ": a package-level variable is shared by every task that runs this code: " & Names);
            end if;
         end Found;
      begin
         --  A subprogram's subunit declares only its own locals (its with
         --  clauses, if any, come before the separate).
         if Ada.Strings.Fixed.Index (Code_Of (Raw), "separate (") > 0
           and then Ada.Strings.Fixed.Index (Code_Of (Raw), "package body") = 0
         then
            return;
         end if;
         Package_Objects (Raw, Found'Access);
      end Check;

      function Flags (Text : String) return Boolean is
         Any : Boolean := False;

         procedure Found (Names : String; Line : Positive) is
            pragma Unreferenced (Names, Line);
         begin
            Any := True;
         end Found;
      begin
         Package_Objects (Text, Found'Access);
         return Any;
      end Flags;

      LF : constant Character := ASCII.LF;

      --  What the check must tell apart, checked before any source.
      Samples : constant Guard_Sample_List :=
        [Sample ("package body P is" & LF & "   Count : Natural := 0;" & LF & "end P;", Flagged => True),
         Sample ("package body P is" & LF & "   First," & LF & "   Second" & LF & "     : Natural;" & LF & "end P;",
                 Flagged => True),
         Sample ("package body P is" & LF & "   package Inner is" & LF & "      Cache : Natural;" & LF
                 & "   end Inner;" & LF & "   package body Inner is" & LF & "   end Inner;" & LF & "end P;",
                 Flagged => True),
         Sample ("package body P is" & LF & "   procedure Q is" & LF & "      Local : Natural := 0;" & LF
                 & "   begin" & LF & "      if Local = 0 then" & LF & "         null;" & LF & "      end if;" & LF
                 & "   end Q;" & LF & "   Late : Natural;" & LF & "end P;", Flagged => True),
         Sample ("package body P is" & LF & "   Limit : constant Natural := 3;" & LF
                 & "   Failed : exception;" & LF & "   type R is record" & LF & "      Field : Natural;" & LF
                 & "   end record;" & LF & "   procedure Q (X : Natural) is" & LF & "      Local : Natural := X;" & LF
                 & "   begin" & LF & "      null;" & LF & "   end Q;" & LF & "   function F return Natural is (1);" & LF
                 & "   Alias : Natural renames Other;" & LF & "   protected Guard is" & LF
                 & "      procedure Set;" & LF & "   private" & LF & "      State : Natural := 0;" & LF
                 & "   end Guard;" & LF & "end P;", Flagged => False)];

      procedure Check_All (Pattern : String) is
         Found : constant Project_Tools.Files.Path_List :=
           Project_Tools.Files.List_Tree (Root & "/src", Pattern, Generated_Directories);
      begin
         for Item of Found loop
            Check (To_String (Item));
            Checked.Include (Ada.Directories.Simple_Name (To_String (Item)));
         end loop;
         if Found'Length = 0 then
            Report ("src/" & Pattern & ": no source matches; update Check_Shared_Package_State");
         end if;
      end Check_All;
   begin
      Require_Tells_Apart
        ("Check_Shared_Package_State", "sample", Samples, Flags'Access,
         Flagged_Is => "a package-level variable", Quiet_Is => "no shared state");
      Check_All ("files-file_system-thumbnails.ad?");
      Check_All ("files-images*.ad?");
      --  The worker tasks of Files.Application.Background_Slots, and every
      --  unit that instantiates it: its Read runs on the worker.
      Check_All ("files-application-background_slots.ad?");
      --  An instance by any spelling: "new Files.Application.Background_Slots",
      --  "new Application.Background_Slots", "new Background_Slots".
      for Item of Project_Tools.Files.List_Tree (Root & "/src", "files-*.adb", Generated_Directories) loop
         declare
            Toks : constant Tokens.Token_List :=
              Tokens.Tokens_Of (Project_Tools.Files.Read_Raw_File (To_String (Item)));

            --  Whether the name after "new" at Index ends in Background_Slots.
            function Instantiates_Slots (Index : Positive) return Boolean is
               use type Tokens.Token_Kind;
               Here : Positive := Index + 1;
            begin
               while Here + 2 <= Toks.Last_Index and then Toks (Here).Kind = Tokens.Word
                 and then Tokens.Is_Symbol (Toks (Here + 1), ".")
               loop
                  Here := Here + 2;
               end loop;
               return Here <= Toks.Last_Index and then Tokens.Is_Word (Toks (Here), "background_slots");
            end Instantiates_Slots;
         begin
            for Index in Toks.First_Index .. Toks.Last_Index - 1 loop
               if Tokens.Is_Word (Toks (Index), "new") and then Instantiates_Slots (Index) then
                  Instances := Instances + 1;
                  declare
                     Stem : constant String := Ada.Directories.Base_Name (To_String (Item));
                  begin
                     if not Checked.Contains (Stem & ".adb") then
                        Check_All (Stem & ".ad?");
                     end if;
                  end;
               end if;
            end loop;
         end;
      end loop;
      if Instances < 3 then
         Report ("Check_Shared_Package_State: found" & Instances'Image
                 & " instances of Background_Slots in src/ (the three readers make 3); the search is broken");
      end if;
      --  What those Reads run: the info pane's extra-info readers, the
      --  folder tree's listing (and the classifying and sorting it does),
      --  and the path primitives both stand on.
      Check_All ("files-file_system-content_info*.ad?");
      Check_All ("files-extra_info.ads");
      Check_All ("files-file_system-load_subdirectories.adb");
      Check_All ("files-item_lists*.ad?");
      Check_All ("files-file_types*.ad?");
      Check_All ("files-io-fs_primitives*.ad?");
      --  Its worker runs a tree walk on a large stack while the caller waits.
      Check_All ("files-file_system-support.adb");

      --  Every unit that runs a task of its own is checked above, or says
      --  here why its package-level variables are not shared with the task.
      declare
         Main_Thread_State : constant Name_Sets.Set :=
           Name_Sets.Union
             --  Reaper is set and read by Ensure_Reaper and Shutdown only, on
             --  the thread that starts jobs; the reaper task touches neither.
             (Name_Sets.To_Set ("files-jobs-process.adb"),
              --  The monitor task reads the report label from a protected
              --  object and the report folder from the environment; the
              --  package's report variables are Scavenge's and Clean_Report's.
              --  The task's body is a subunit of the package's, declaring
              --  no package state of its own.
              Name_Sets.Union
                (Name_Sets.To_Set ("files-jobs-scavenger.adb"),
                 Name_Sets.To_Set ("files-jobs-scavenger-coordinator_monitor.adb")));
      begin
         for Item of Project_Tools.Files.List_Tree (Root & "/src", "*.adb", Generated_Directories) loop
            declare
               Path : constant String := To_String (Item);
               Name : constant String := Ada.Directories.Simple_Name (Path);
               Code : constant String := Code_Of (To_String (Project_Tools.Text.Read_Text_File (Path)));
            begin
               if Ada.Strings.Fixed.Index (Code, "task body") > 0
                 and then not Checked.Contains (Name)
                 and then not Main_Thread_State.Contains (Name)
               then
                  Report ("src/" & Name & " runs a task: add it to Check_Shared_Package_State,"
                     & " or say there why its package state is not shared");
               end if;
            end;
         end loop;
      end;
   end Check_Shared_Package_State;
