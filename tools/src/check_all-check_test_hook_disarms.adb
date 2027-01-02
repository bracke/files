with Ada.Strings.Maps;
separate (Check_All)
   procedure Check_Test_Hook_Disarms is
      use Tokens;

      --  A process-wide test hook: the procedure of Files.<Unit>.Testing that
      --  arms it and the one that disarms it. Where both are one procedure,
      --  Off is the argument that disarms it ("false", "0"), and a call with
      --  any other arms it.
      --  Where the arming procedure has overloads, Arity is the number of
      --  arguments of the one that arms (0: any call of the name arms).
      type Hook is record
         Unit   : Unbounded_String;
         Arm    : Unbounded_String;
         Disarm : Unbounded_String;
         Off    : Unbounded_String;
         Arity  : Natural := 0;
      end record;

      function Pair (Unit, Arm, Disarm : String; Off : String := ""; Arity : Natural := 0) return Hook is
        (Unit   => To_Unbounded_String (Unit),
         Arm    => To_Unbounded_String (Arm),
         Disarm => To_Unbounded_String (Disarm),
         Off    => To_Unbounded_String (Off),
         Arity  => Arity);

      type Hook_List is array (Positive range <>) of Hook;

      --  Every hook of the Testing specs in tests/tests/src, which
      --  Check_Hook_Table below holds this list to.
      Hooks : constant Hook_List :=
        [Pair ("io.durability", "fail_syncs_ending_with", "clear"),
         Pair ("io.durability", "fail_stage_sync", "clear"),
         Pair ("file_identities", "set_unavailable", "set_unavailable", Off => "false"),
         Pair ("file_system", "change_source_after_copy", "stop_changing_source"),
         Pair ("file_system", "pause_copy_until_cancelled", "stop_pausing_copy"),
         Pair ("file_system", "spoil_copies", "stop_spoiling_copies"),
         Pair ("operations.archives", "pause_archive_until_cancelled", "stop_pausing_archive"),
         Pair ("file_system", "fail_directory_restore", "stop_failing_directory_restore"),
         Pair ("file_system", "fail_owned_delete", "stop_failing_owned_delete"),
         Pair ("file_system", "refuse_creation_matches", "refuse_creation_matches", Off => "false"),
         Pair ("file_system", "refuse_hard_links", "refuse_hard_links", Off => "false"),
         Pair ("file_system", "pause_sweep_work", "resume_sweep_work"),
         Pair ("file_system", "watch_registry_waits", "watch_registry_waits", Off => "false"),
         Pair ("folder_size.measuring", "fail_result_reads", "fail_result_reads", Off => "0"),
         Pair ("io.fs_primitives", "refuse_lookups", "stop_refusing_lookups"),
         Pair ("undo.journal", "refuse_reads", "refuse_reads", Off => "0"),
         Pair ("job_drivers.operation", "fail_after_merge", "stop_failing_after_merge"),
         Pair ("settings.path_references", "simulate_folding_host", "simulate_folding_host", Off => "false"),
         Pair ("file_system.permissions", "watch_ownership_changes", "stop_watching_ownership_changes"),
         Pair ("jobs.process", "refuse_next_launch", "clear_refusal"),
         Pair ("jobs.process", "shorten_cancel_grace", "restore_cancel_grace"),
         Pair ("file_system.search", "cap_results", "restore_result_cap"),
         Pair ("file_system.trash", "change_trashed_after_copy", "stop_changing_trashed"),
         Pair ("file_system.trash", "refuse_native_trash", "refuse_native_trash", Off => "false"),
         Pair ("operations.undo_recording", "count_undo_records", "count_undo_records", Off => "false"),
         Pair ("operations.undo_recording", "refuse_records", "refuse_records", Off => "false"),
         Pair ("operations.undo_recording", "fake_checkpoint_clock", "fake_checkpoint_clock", Off => "false"),
         Pair ("file_system.trash", "withhold_trash_location", "withhold_trash_location", Off => "false"),
         --  The live keymap's override (Id, Value); the overload on a
         --  keymap of the test's own (Map, Id, Value) arms nothing.
         Pair ("commands", "set_shortcut_override", "reset_shortcut_overrides", Arity => 2),
         Pair ("file_system.recovery", "set_registry_wait_hook", "set_registry_wait_hook", Off => "null")];

      --  How a Testing procedure that arms something is named: one of these
      --  starts its name.
      Arming_Prefixes : constant String_List :=
        [To_Unbounded_String ("refuse_"),
         To_Unbounded_String ("fail_"),
         To_Unbounded_String ("pause_"),
         To_Unbounded_String ("fake_"),
         To_Unbounded_String ("simulate_"),
         To_Unbounded_String ("watch_"),
         To_Unbounded_String ("change_"),
         To_Unbounded_String ("count_"),
         To_Unbounded_String ("set_unavailable")];

      --  Arming procedures that arm one object rather than the process (unit
      --  and name): nothing is left armed for the next test once the object
      --  is gone.
      Per_Object : constant String_List :=
        [To_Unbounded_String ("jobs.process.simulate_failed_stop"),
         To_Unbounded_String ("jobs.process.release_owner")];

      --  Testing procedures that change nothing through a parameter (every
      --  one of mode in) yet leave nothing armed: each writes a file or a
      --  folder the test owns, reads the environment again (an
      --  Environment_Guard restores it), records one task's own value, or
      --  moves state a window's own Forget drops, or takes back part of
      --  what a paired hook armed. Any other such procedure
      --  writes process state, so it is a hook to pair (or one-object).
      No_Lasting_State : constant String_List :=
        --  The first holds a window open (Kept_Open_Key) for its own
        --  release, and lets it go again before returning or raising.
        [To_Unbounded_String ("application.windows.close_windows_asked_to"),
         To_Unbounded_String ("application.windows.release_with_column_drag"),
         To_Unbounded_String ("commands.clear_shortcut_override"),
         To_Unbounded_String ("diagnostics.forget_event_loop_failures"),
         To_Unbounded_String ("diffing.write_in_place"),
         To_Unbounded_String ("extracting.extract"),
         To_Unbounded_String ("file_system.delete_owned_tree"),
         To_Unbounded_String ("file_system.install_from_environment"),
         To_Unbounded_String ("io.durability.install_from_environment"),
         To_Unbounded_String ("operations.archives.install_from_environment"),
         To_Unbounded_String ("jobs.cleanup.install_from_environment"),
         To_Unbounded_String ("file_system.search.install_from_environment"),
         To_Unbounded_String ("file_system.thumbnails.prune_thumbnail_cache"),
         To_Unbounded_String ("io.errors.record_code"),
         To_Unbounded_String ("job_drivers.operation.replace_result_kind"),
         To_Unbounded_String ("job_drivers.operation.replace_result_recent"),
         To_Unbounded_String ("job_drivers.operation.replace_result_notice"),
         To_Unbounded_String ("jobs.context.clean_session_stages"),
         To_Unbounded_String ("jobs.context.record_created"),
         To_Unbounded_String ("localization.reread_locale_environment"),
         To_Unbounded_String ("model.save_journal_to"),
         To_Unbounded_String ("refresh.publish_batch"),
         To_Unbounded_String ("refresh.replace_result_flags"),
         --  A query of the watch's pacing, renaming the body's: it arms
         --  nothing, its "watch_" prefix notwithstanding.
         To_Unbounded_String ("refresh.watch.watch_refresh_due"),
         To_Unbounded_String ("transfer_jobs.write_request"),
         To_Unbounded_String ("transfer_jobs.write_result"),
         To_Unbounded_String ("transfer_jobs.write_checkpoint"),
         To_Unbounded_String ("undo.journal.save_stacks")];

      package Name_Sets is new Ada.Containers.Indefinite_Hashed_Sets
        (Element_Type => String, Hash => Ada.Strings.Hash, Equivalent_Elements => "=");

      procedure Refuse (Message : String) is
      begin
         Report (Message);
      end Refuse;

      --  A hook's unit as a call names it before ".Testing": its last
      --  part ("durability" of "io.durability").
      function Leaf (Unit : Unbounded_String) return String is
        (To_String (Unit) (Ada.Strings.Fixed.Index (To_String (Unit), ".", Ada.Strings.Backward) + 1
                           .. Length (Unit)));

      --  Whether Toks (Index) names <Unit>.Testing.<Name> (whatever comes
      --  before <Unit>), and not as an attribute's prefix.
      function Names (Toks : Token_List; Index : Positive; Unit, Name : String) return Boolean is
        (Index >= Toks.First_Index + 4
         and then Word_At (Toks, Index, Name)
         and then Is_Symbol (Toks (Index - 1), ".")
         and then Is_Word (Toks (Index - 2), "testing")
         and then Is_Symbol (Toks (Index - 3), ".")
         and then Is_Word (Toks (Index - 4), Unit)
         and then not Symbol_At (Toks, Index + 1, "'"));

      --  Whether the call named at Toks (Index) takes the one word Text as
      --  its first argument.
      function First_Argument_Is (Toks : Token_List; Index : Positive; Text : String) return Boolean is
        (Symbol_At (Toks, Index + 1, "(")
         and then Index + 3 <= Toks.Last_Index
         and then Toks (Index + 2).Kind = Word
         and then To_String (Toks (Index + 2).Text) = Text
         and then (Is_Symbol (Toks (Index + 3), ",") or else Is_Symbol (Toks (Index + 3), ")")));

      --  How many arguments the call named at Toks (Index) passes.
      function Argument_Count (Toks : Token_List; Index : Positive) return Natural is
        (if Symbol_At (Toks, Index + 1, "(") then Group_Arguments (Toks, Index + 1) else 0);

      function Arms (Toks : Token_List; Index : Positive; Item : Hook) return Boolean is
        (Names (Toks, Index, Leaf (Item.Unit), To_String (Item.Arm))
         and then (Item.Arity = 0 or else Argument_Count (Toks, Index) = Item.Arity)
         and then (Item.Off = Null_Unbounded_String
                   or else not First_Argument_Is (Toks, Index, To_String (Item.Off))));

      function Disarms (Toks : Token_List; Index : Positive; Item : Hook) return Boolean is
        (Names (Toks, Index, Leaf (Item.Unit), To_String (Item.Disarm))
         and then (Item.Off = Null_Unbounded_String
                   or else First_Argument_Is (Toks, Index, To_String (Item.Off))));

      function Disarms_In (Toks : Token_List; From, To : Natural; Item : Hook) return Boolean is
        (for some Index in Natural'Max (From, Toks.First_Index) .. Natural'Min (To, Toks.Last_Index) =>
            Disarms (Toks, Index, Item));

      --  A construct "end" closes, by the indices of its tokens: its start,
      --  its "begin" (0 before it has one, and for one that has none), its
      --  "exception" (0 for none) and its "end".
      type Frame_Kind is (Subprogram, Program_Unit, Block, Other);

      type Frame is record
         Kind    : Frame_Kind := Other;
         Name    : Unbounded_String;
         Start   : Positive := 1;
         Body_At : Natural := 0;
         Handler : Natural := 0;
         Stop    : Natural := 0;
      end record;

      package Frame_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Frame);

      --  Every construct of Toks that "end" closes, in the order of their
      --  ends; Balanced is False when an "end" closes nothing or a construct
      --  is left open, and the structure could not be followed.
      procedure Parse (Toks : Token_List; Frames : out Frame_Vectors.Vector; Balanced : out Boolean) is separate;

      --  Whether Toks (From .. To) disarm Item: by its disarm itself, or by
      --  calling a subprogram declared inside Within that does.
      function Reaches
        (Toks   : Token_List;
         Frames : Frame_Vectors.Vector;
         Within : Frame;
         From   : Natural;
         To     : Natural;
         Item   : Hook) return Boolean is
      begin
         if Disarms_In (Toks, From, To, Item) then
            return True;
         end if;
         for Callee of Frames loop
            if Callee.Kind = Subprogram
              and then Within.Start < Callee.Start
              and then Callee.Stop < Within.Stop
              and then Disarms_In (Toks, Callee.Start, Callee.Stop, Item)
              and then (for some Index in From .. Natural'Min (To, Toks.Last_Index) =>
                          Toks (Index).Kind = Word and then Toks (Index).Text = Callee.Name)
            then
               return True;
            end if;
         end loop;
         return False;
      end Reaches;

      --  Whether an arm of the handler at Toks (Handler) (up to Stop) that
      --  catches a test's failure -- "others", or AUnit's Assertion_Error --
      --  disarms Item: an arm for another exception lets a failed assertion
      --  pass it with the hook still armed.
      function Failure_Arm_Reaches
        (Toks    : Token_List;
         Frames  : Frame_Vectors.Vector;
         Within  : Frame;
         Handler : Positive;
         Stop    : Natural;
         Item    : Hook) return Boolean
      is
         Arm_Start : Natural := 0;
         Catches   : Boolean := False;
         Index     : Positive := Handler + 1;

         function Arm_Disarms (Last : Natural) return Boolean is
           (Arm_Start > 0 and then Catches and then Reaches (Toks, Frames, Within, Arm_Start, Last, Item));
      begin
         while Index < Stop loop
            declare
               --  A construct nested in an arm (a case statement, a block)
               --  holds "when"s of its own, which start no arm here.
               Nested_Stop : Natural := 0;
            begin
               for Nested of Frames loop
                  if Nested.Start = Index and then Nested.Stop < Stop then
                     Nested_Stop := Natural'Max (Nested_Stop, Nested.Stop);
                  end if;
               end loop;
               if Nested_Stop > 0 then
                  Index := Nested_Stop + 1;
               elsif Is_Word (Toks (Index), "when") and then not Word_At (Toks, Index - 1, "exit") then
                  if Arm_Disarms (Index - 1) then
                     return True;
                  end if;
                  Arm_Start := Index;
                  Catches := False;
                  Index := Index + 1;
                  while Index < Stop and then not Is_Symbol (Toks (Index), "=>") loop
                     Catches := Catches
                       or else Is_Word (Toks (Index), "others")
                       or else Is_Word (Toks (Index), "assertion_error");
                     Index := Index + 1;
                  end loop;
                  Index := Index + 1;
               else
                  Index := Index + 1;
               end if;
            end;
         end loop;
         return Arm_Disarms (Stop);
      end Failure_Arm_Reaches;

      --  A guard type, and a hook its Finalize disarms.
      type Guard is record
         Type_Name : Unbounded_String;
         Disarmed  : Positive := 1;
      end record;

      package Guard_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Guard);

      --  Each Finalize body of Toks, with the type it finalizes (the last
      --  name before the ")" of its parameter) and each hook it disarms.
      procedure Collect_Guards (Toks : Token_List; Into : in out Guard_Vectors.Vector) is
         Frames   : Frame_Vectors.Vector;
         Balanced : Boolean;
      begin
         Parse (Toks, Frames, Balanced);
         --  A source that cannot be followed is refused by Problem.
         if not Balanced then
            return;
         end if;
         for Finalizer of Frames loop
            if Finalizer.Kind = Subprogram and then Finalizer.Name = "finalize" then
               for Close in Finalizer.Start .. Finalizer.Stop loop
                  if Is_Symbol (Toks (Close), ")") then
                     if Close > Finalizer.Start + 1 and then Toks (Close - 1).Kind = Word then
                        for Which in Hooks'Range loop
                           if Disarms_In (Toks, Finalizer.Start, Finalizer.Stop, Hooks (Which)) then
                              Into.Append (Guard'(Type_Name => Toks (Close - 1).Text, Disarmed => Which));
                           end if;
                        end loop;
                     end if;
                     exit;
                  end if;
               end loop;
            end if;
         end loop;
      end Collect_Guards;

      --  Whether the arming of Hooks (Which) at Toks (Index) is undone on the
      --  failure path: by a handler of a construct around it, by the handler
      --  of a block right after it, or by a guard object a subprogram around
      --  it declares.
      function Covered
        (Toks   : Token_List;
         Frames : Frame_Vectors.Vector;
         Guards : Guard_Vectors.Vector;
         Index  : Positive;
         Which  : Positive) return Boolean is separate;

      --  What is wrong with Toks, the source of a test, or "": a hook armed
      --  and not disarmed on the failure path, or a use clause or renaming
      --  of a Testing package with hooks, which would hide their calls.
      function Problem (Toks : Token_List; Guards : Guard_Vectors.Vector) return String is
         Frames   : Frame_Vectors.Vector;
         Balanced : Boolean;
      begin
         for Index in Toks.First_Index .. Toks.Last_Index loop
            --  "use type" makes only operators visible, which hide no call.
            if (Is_Word (Toks (Index), "use")
                and then not Word_At (Toks, Index + 1, "type")
                and then not Word_At (Toks, Index + 1, "all"))
              or else Is_Word (Toks (Index), "renames")
            then
               declare
                  Next : Positive := Index + 1;
               begin
                  while Next + 2 <= Toks.Last_Index
                    and then Toks (Next).Kind = Word
                    and then Is_Symbol (Toks (Next + 1), ".")
                  loop
                     for Item of Hooks loop
                        if Is_Word (Toks (Next), Leaf (Item.Unit))
                          and then Is_Word (Toks (Next + 2), "testing")
                        then
                           return "line" & Toks (Index).Line'Image & ": a use clause or renaming of Files."
                             & To_String (Item.Unit) & ".Testing hides its hooks' calls; name them in full";
                        end if;
                     end loop;
                     Next := Next + 2;
                  end loop;
               end;
            end if;
         end loop;

         Parse (Toks, Frames, Balanced);
         if not Balanced then
            return "its begin/end structure could not be followed to find its exception handlers";
         end if;
         for Index in Toks.First_Index .. Toks.Last_Index loop
            for Which in Hooks'Range loop
               if Arms (Toks, Index, Hooks (Which)) and then not Covered (Toks, Frames, Guards, Index, Which) then
                  return "line" & Toks (Index).Line'Image & ": " & To_String (Hooks (Which).Arm)
                    & " is armed with no exception handler (of the test, or of the block right after it) that calls "
                    & To_String (Hooks (Which).Disarm)
                    & (if Hooks (Which).Off = Null_Unbounded_String then ""
                       else " (" & To_String (Hooks (Which).Off) & ")")
                    & ", and no guard object whose Finalize does: a failure leaves it armed for the tests after it";
               end if;
            end loop;
         end loop;
         return "";
      end Problem;

      --  Every hook-arming procedure of the Testing specs is paired here (or
      --  listed as arming one object), and every pair names procedures the
      --  specs declare: a new hook cannot slip past this check unpaired.
      procedure Check_Hook_Table is separate;

      --  The check itself, on every shape it exists for: if it stopped
      --  telling them apart, the tree search below would pass on every test.
      function Make (Text : String; Flagged : Boolean) return Guard_Sample renames Sample;

      subtype Sample_List is Guard_Sample_List;

      LF : constant Character := ASCII.LF;

      Samples : constant Sample_List :=
        [Make ("procedure Test is" & LF & "begin" & LF
               & "   Files.IO.Durability.Testing.Fail_Stage_Sync;" & LF & "   Check;" & LF
               & "   Files.IO.Durability.Testing.Clear;" & LF & "end Test;",
               Flagged => True),
         Make ("procedure Test is" & LF & "begin" & LF
               & "   Files.IO.Durability.Testing.Fail_Stage_Sync;" & LF & "   Check;" & LF
               & "   Files.IO.Durability.Testing.Clear;" & LF
               & "exception" & LF & "   when others =>" & LF
               & "      Files.IO.Durability.Testing.Clear;" & LF & "      raise;" & LF & "end Test;",
               Flagged => False),
         Make ("procedure Test is" & LF & "begin" & LF
               & "   Files.File_Identities.Testing.Set_Unavailable (True);" & LF
               & "   begin" & LF & "      Check;" & LF
               & "      Files.File_Identities.Testing.Set_Unavailable (False);" & LF
               & "   exception" & LF & "      when others =>" & LF
               & "         Files.File_Identities.Testing.Set_Unavailable (False);" & LF & "         raise;" & LF
               & "   end;" & LF & "end Test;",
               Flagged => False),
         Make ("procedure Test is" & LF
               & "   procedure Cleanup is" & LF & "   begin" & LF
               & "      Files.Operations.Undo_Recording.Testing.Count_Undo_Records (False);" & LF & "   end Cleanup;"
                 & LF
               & "   procedure Prepare is" & LF & "   begin" & LF
               & "      Files.Operations.Undo_Recording.Testing.Count_Undo_Records (True);" & LF & "   end Prepare;"
                 & LF
               & "begin" & LF & "   Prepare;" & LF & "   if Ready then" & LF & "      Check;" & LF & "   end if;" & LF
               & "   Cleanup;" & LF
               & "exception" & LF & "   when others =>" & LF & "      Cleanup;" & LF & "      raise;" & LF
               & "end Test;",
               Flagged => False),
         Make ("procedure Test is" & LF & "begin" & LF
               & "   Files.Folder_Size.Measuring.Testing.Fail_Result_Reads (3);" & LF & "   Check;" & LF
               & "exception" & LF & "   when others =>" & LF
               & "      Files.Jobs.Process.Testing.Clear_Refusal;" & LF & "      raise;" & LF & "end Test;",
               Flagged => True),
         Make ("type Launch_Guard is new Ada.Finalization.Limited_Controlled with null record;" & LF
               & "overriding procedure Finalize (Guard : in out Launch_Guard) is" & LF & "begin" & LF
               & "   Files.Jobs.Process.Testing.Clear_Refusal;" & LF & "end Finalize;" & LF
               & "procedure Test is" & LF & "   Guard : Launch_Guard;" & LF & "begin" & LF
               & "   Files.Jobs.Process.Testing.Refuse_Next_Launch;" & LF & "   Check;" & LF & "end Test;",
               Flagged => False),
         Make ("procedure Test is" & LF & "begin" & LF
               & "   Files.File_System.Trash.Testing.Refuse_Native_Trash (False);" & LF & "end Test;",
               Flagged => False),
         Make ("procedure Test is" & LF & "begin" & LF
               & "   Files.File_System.Trash.Testing.Refuse_Native_Trash (Refuse);" & LF
               & "   for Item of Items loop" & LF & "      Check (Item);" & LF & "   end loop;" & LF
               & "exception" & LF & "   when others =>" & LF
               & "      Files.File_System.Trash.Testing.Refuse_Native_Trash (True);" & LF & "      raise;" & LF
               & "end Test;",
               Flagged => True),
         Make ("procedure Test is" & LF & "begin" & LF
               & "   Files.IO.Durability.Testing.Fail_Stage_Sync;" & LF & "   Check;" & LF
               & "   Files.IO.Durability.Testing.Clear;" & LF
               & "exception" & LF & "   when Constraint_Error =>" & LF
               & "      Files.IO.Durability.Testing.Clear;" & LF & "      raise;" & LF & "end Test;",
               Flagged => True),
         Make ("procedure Test is" & LF & "begin" & LF
               & "   Files.IO.Durability.Testing.Fail_Stage_Sync;" & LF & "   Check;" & LF
               & "   Files.IO.Durability.Testing.Clear;" & LF
               & "exception" & LF & "   when Constraint_Error =>" & LF & "      case Kind is" & LF
               & "         when others =>" & LF & "            Files.IO.Durability.Testing.Clear;" & LF
               & "      end case;" & LF & "      raise;" & LF
               & "   when AUnit.Assertions.Assertion_Error =>" & LF & "      raise;" & LF & "end Test;",
               Flagged => True),
         Make ("procedure Test is" & LF & "begin" & LF
               & "   Files.IO.Durability.Testing.Fail_Stage_Sync;" & LF & "   Check;" & LF
               & "   Files.IO.Durability.Testing.Clear;" & LF
               & "exception" & LF & "   when Constraint_Error =>" & LF & "      raise;" & LF
               & "   when Failure : others =>" & LF & "      Files.IO.Durability.Testing.Clear;" & LF
               & "      raise;" & LF & "end Test;",
               Flagged => False),
         Make ("procedure Test is" & LF & "   use Files.IO.Durability.Testing;" & LF & "begin" & LF
               & "   null;" & LF & "end Test;",
               Flagged => True)];

      Guards : Guard_Vectors.Vector;

      --  The suite has some 850 test bodies; far fewer means the tree search
      --  found the wrong folder.
      Least_Test_Bodies : constant := 500;
      Scanned           : Natural := 0;

      function Leaves_Armed (Text : String) return Boolean is
         Toks         : constant Token_List := Tokens_Of (Text);
         Sample_Guard : Guard_Vectors.Vector;
      begin
         Collect_Guards (Toks, Sample_Guard);
         return Problem (Toks, Sample_Guard) /= "";
      end Leaves_Armed;
   begin
      Require_Tells_Apart
        ("Check_Test_Hook_Disarms", "sample", Samples, Leaves_Armed'Access,
         Flagged_Is => "an armed one", Quiet_Is => "a disarmed hook");

      Check_Hook_Table;

      for Source of Project_Tools.Files.List_Tree (Root & "/tests/tests/src", "files_suite*.ad?", Generated_Directories)
      loop
         Collect_Guards (Tokens_Of (Project_Tools.Files.Read_Raw_File (To_String (Source))), Guards);
      end loop;
      for Source of Project_Tools.Files.List_Tree (Root & "/tests/tests/src", "files_suite*.adb", Generated_Directories)
      loop
         Scanned := Scanned + 1;
         declare
            Found : constant String :=
              Problem (Tokens_Of (Project_Tools.Files.Read_Raw_File (To_String (Source))), Guards);
         begin
            if Found /= "" then
               Refuse (To_String (Source) & ": " & Found);
            end if;
         end;
      end loop;
      --  A suite moved or renamed would leave nothing to check: report the
      --  check broken rather than pass for nothing.
      if Scanned < Least_Test_Bodies then
         Refuse
           ("check_all's Check_Test_Hook_Disarms scanned" & Scanned'Image
            & " test bodies under tests/tests/src (fewer than" & Least_Test_Bodies'Image
            & "): the suite moved, and the check would pass for nothing");
      end if;
   end Check_Test_Hook_Disarms;
