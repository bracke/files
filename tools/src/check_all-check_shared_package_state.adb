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

      --  The package-level variables src/ is allowed, each group with why
      --  it may be one: "file: names" as Package_Objects reports them,
      --  separated by '|'.
      function Set_Of (Items : String) return Name_Sets.Set is
         Result : Name_Sets.Set;
         First  : Positive := Items'First;
      begin
         for Index in Items'Range loop
            if Items (Index) = '|' then
               Result.Include (Items (First .. Index - 1));
               First := Index + 1;
            end if;
         end loop;
         if First <= Items'Last then
            Result.Include (Items (First .. Items'Last));
         end if;
         return Result;
      end Set_Of;

      --  Test seams, in the private parts of specs, set only by the suite through a *.Testing child (and held to their
      --  disarm by Check_Test_Hook_Disarms); production never writes them.
      Group_1 : constant Name_Sets.Set :=
        Set_Of
          ("files-file_identities.ads: test_identity_unavailable" & "|"
           & "files-file_system.ads: after_metadata" & "|"
           & "files-file_system.ads: during_byte_copy" & "|"
           & "files-file_system.ads: refuse_directory_restore" & "|"
           & "files-file_system.ads: refuse_owned_delete" & "|"
           & "files-file_system.ads: refuse_creation_match" & "|"
           & "files-file_system.ads: during_sweep_work" & "|"
           & "files-file_system-copying.ads: refuse_hard_links" & "|"
           & "files-file_system-copying.ads: digest_reads" & "|"
           & "files-file_system-permissions.ads: before_ownership_change" & "|"
           & "files-file_system-trash.ads: native_trash_refused" & "|"
           & "files-file_system-trash.ads: trash_location_withheld" & "|"
           & "files-file_system-trash.ads: after_restore_copy" & "|"
           & "files-folder_size-measuring.ads: test_unreadable_results" & "|"
           & "files-folder_size-measuring.ads: test_helper_starts" & "|"
           & "files-job_drivers-operation.ads: after_merge" & "|"
           & "files-jobs-cleanup.ads: delay_scale" & "|"
           & "files-jobs-process.ads: test_refuse_next_launch" & "|"
           & "files-jobs-process.ads: test_removal_attempts" & "|"
           & "files-jobs-process.ads: test_cleanup_launches" & "|"
           & "files-jobs-process.ads: test_cancel_grace_milliseconds" & "|"
           & "files-file_system-search.ads: test_result_cap" & "|"
           & "files-operations-archives.ads: during_archive_work" & "|"
           & "files-operations-undo_recording.ads: checkpoint_clock" & "|"
           & "files-operations-undo_recording.ads: undo_record_attempted" & "|"
           & "files-operations-undo_recording.ads: records_refused" & "|"
           & "files-undo-journal.ads: refused_reads" & "|"
           & "files-settings-path_references.ads: folds_paths" & "|"
           & "files-application-windows.ads: kept_open_key" & "|"
           & "files-file_system-recovery.adb: wait_hook");

      --  A helper process's own job: its context and the storage port File_System installs at elaboration, one per
      --  process.
      Group_2 : constant Name_Sets.Set :=
        Set_Of
          ("files-jobs-context.ads: current" & "|"
           & "files-jobs-context.adb: foreground_job" & "|"
           & "files-jobs-context.adb: foreground_paths" & "|"
           & "files-jobs-context.adb: foreground_records" & "|"
           & "files-jobs-storage.adb: staging_remover" & "|"
           & "files-jobs-storage.adb: transport_remover" & "|"
           & "files-jobs-storage.adb: creation_matcher" & "|"
           & "files-jobs-storage.adb: revision_reader" & "|"
           & "files-undo-journal.adb: last_checkpoint");

      --  Process-wide memos and registries the window's thread alone reads and moves (the catalogs, the locale, the
      --  keymap in force, measured text, parsed icons and fonts, account names, the settings file last read and
      --  written, the window keys handed out, the screen-reader bridge's trees, the background reads counted for the
      --  suite).
      Group_3 : constant Name_Sets.Set :=
        Set_Of
          ("files-localization.adb: runtime" & "|"
           & "files-localization.adb: initialized" & "|"
           & "files-localization.adb: available" & "|"
           & "files-localization.adb: loaded_locales" & "|"
           & "files-localization.adb: humanize_loaded" & "|"
           & "files-localization.adb: text_cache" & "|"
           & "files-localization-locales.adb: locale_memo_valid" & "|"
           & "files-localization-locales.adb: locale_memo_value" & "|"
           & "files-localization-locales.adb: category_memos" & "|"
           & "files-commands.adb: live" & "|"
           & "files-rendering-geometry.adb: cached_time_width" & "|"
           & "files-rendering-geometry.adb: cached_time_width_height" & "|"
           & "files-rendering-geometry.adb: cached_time_width_locale" & "|"
           & "files-rendering.adb: parsed_assets" & "|"
           & "files-rendering-text.adb: pool" & "|"
           & "files-rendering-text.adb: pool_clock" & "|"
           & "files-rendering-text.adb: coverage_key" & "|"
           & "files-application-icon_assets.adb: chosen" & "|"
           & "files-extension_labels.adb: cache" & "|"
           & "files-extension_labels.adb: pool" & "|"
           & "files-extension_labels.adb: uses" & "|"
           & "files-extension_labels.adb: current" & "|"
           & "files-extension_labels.adb: failed_height" & "|"
           & "files-extension_labels.adb: failed_at" & "|"
           & "files-extension_labels.adb: failed_labels" & "|"
           & "files-file_system-account_names.adb: caches" & "|"
           & "files-settings-storage.adb: seen_path" & "|"
           & "files-settings-storage.adb: seen_text" & "|"
           & "files-settings-storage.adb: seen_base" & "|"
           & "files-settings-storage.adb: seen_known" & "|"
           & "files-settings-storage.adb: written_count" & "|"
           & "files-application.adb: last_key" & "|"
           & "files-application-accessibility.adb: trees" & "|"
           & "files-application-accessibility.adb: inputs" & "|"
           & "files-application-accessibility.adb: waiting" & "|"
           & "files-application-accessibility.adb: last_publish" & "|"
           & "files-application-accessibility.adb: focused" & "|"
           & "files-application-accessibility.adb: ranges" & "|"
           & "files-application-accessibility.adb: handles" & "|"
           & "files-application-accessibility.adb: stopped" & "|"
           & "files-application-accessibility.adb: listeners_ignored" & "|"
           & "files-application-accessibility.adb: publish_count" & "|"
           & "files-refresh.adb: dropped_count" & "|"
           & "files-refresh.adb: failed_count" & "|"
           & "files-refresh.adb: started_count" & "|"
           & "files-refresh.adb: installed_count" & "|"
           & "files-recovery_cli.adb: command_failed");

      --  Tasks' own bookkeeping, kept by the thread that starts and stops them and said safe below (Main_Thread_State).
      Group_4 : constant Name_Sets.Set :=
        Set_Of
          ("files-jobs-process.adb: reaper" & "|"
           & "files-jobs-process.adb: reaper_stopped" & "|"
           & "files-jobs-scavenger.adb: report_directory" & "|"
           & "files-jobs-scavenger.adb: previous_report_directory" & "|"
           & "files-jobs-scavenger.adb: previous_report_existed");

      Sanctioned_State : constant Name_Sets.Set :=
        Name_Sets.Union (Name_Sets.Union (Group_1, Group_2), Name_Sets.Union (Group_3, Group_4));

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
         --  Inside a generic's formal part, whose objects are parameters.
         In_Formals : Boolean := False;

         function At_Package_Level return Boolean is
           (not In_Formals and then not Stack.Is_Empty and then Stack.Last_Element.Kind = Package_Scope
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
            elsif Word_At (Toks, Index, "generic") then
               In_Formals := True;
            elsif Word_At (Toks, Index, "package") and then not Word_At (Toks, Index - 1, "with")
              and then not Word_At (Toks, Index - 1, "use")
            then
               In_Formals := False;
               Awaited := True;
               Awaited_Is := Package_Scope;
            elsif (Word_At (Toks, Index, "procedure") or else Word_At (Toks, Index, "function")
                   or else Word_At (Toks, Index, "task") or else Word_At (Toks, Index, "protected")
                   or else Word_At (Toks, Index, "entry"))
              and then not Word_At (Toks, Index - 1, "with") and then not Symbol_At (Toks, Index - 1, "access")
              and then not Word_At (Toks, Index - 1, "access")
            then
               In_Formals := False;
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
                 & "   end Guard;" & LF & "end P;", Flagged => False),
         --  A generic's formal object is a parameter, not package state; a
         --  variable after the generic unit is.
         Sample ("package P is" & LF & "   generic" & LF & "      type T is private;" & LF
                 & "      None : T;" & LF & "   function F return T;" & LF & "end P;", Flagged => False),
         Sample ("package P is" & LF & "   generic" & LF & "      None : Natural;" & LF
                 & "   procedure Q;" & LF & "   Count : Natural;" & LF & "end P;", Flagged => True)];

      procedure Check_All (Pattern : String) is
         Found : constant Project_Tools.Files.Path_List :=
           Src_Files (Pattern, "Check_Shared_Package_State");
      begin
         for Item of Found loop
            Check (To_String (Item));
            Checked.Include (Ada.Directories.Simple_Name (To_String (Item)));
         end loop;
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
      for Item of Src_Files ("files-*.adb", "Check_Shared_Package_State") loop
         declare
            Toks : constant Tokens.Token_List :=
              Tokens.Tokens_Of (Src_Text (To_String (Item)));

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

      --  Every package-level variable anywhere in src/ is one this list
      --  sanctions -- a process-wide memo or a hook -- so a new one is a
      --  decision, not an accident: "file: names" as Package_Objects reports
      --  them. An entry no source declares any more is reported too.
      declare
         Seen : Name_Sets.Set;

         procedure Survey (Path : String) is
            Name : constant String := Ada.Directories.Simple_Name (Path);
            Raw  : constant String := Src_Text (Path);

            procedure Found (Names : String; Line : Positive) is
               Key : constant String := Name & ": " & Names;
            begin
               Seen.Include (Key);
               if not Sanctioned_State.Contains (Key) and then not Suite_Set_Hooks.Contains (Key) then
                  Report ("src/" & Name & ":" & Ada.Strings.Fixed.Trim (Positive'Image (Line), Ada.Strings.Left)
                          & ": a package-level variable no list sanctions (Check_Shared_Package_State's"
                          & " Sanctioned_State): " & Names);
               end if;
            end Found;
         begin
            if Ada.Strings.Fixed.Index (Code_Of (Raw), "separate (") > 0
              and then Ada.Strings.Fixed.Index (Code_Of (Raw), "package body") = 0
            then
               return;
            end if;
            Package_Objects (Raw, Found'Access);
         end Survey;
      begin
         for Item of Src_Files ("*.ad?", "Check_Shared_Package_State", Floor => 500) loop
            Survey (To_String (Item));
         end loop;
         for Key of Sanctioned_State loop
            if not Seen.Contains (Key) then
               Report ("Check_Shared_Package_State: Sanctioned_State names " & Key
                       & ", which no source in src/ declares: drop it");
            end if;
         end loop;
      end;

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
         for Item of Src_Files ("*.adb", "Check_Shared_Package_State") loop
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
