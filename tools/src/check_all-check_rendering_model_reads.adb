separate (Check_All)
   procedure Check_Rendering_Model_Reads is
      --  A frame reads the model and changes none of it; nor does a dispatch
      --  (Files.Interaction), which changes it only through the controller.
      --  Every subprogram in Files.Model or any of its children that takes
      --  the Window_Model "in out" is a mutator; the list is derived from the
      --  specs, so a new child or a new mutator is covered without editing
      --  this check. The window's pointer gestures are refused the same
      --  mutators. A dispatch is refused more: any subprogram outside
      --  Files.Controller (and Interaction's own family) that takes the
      --  model "in out" -- an operation, a refresh, an overlay's edit --
      --  changes it past the controller. A leading name that is a child of
      --  Files ("Model.", "Refresh.", "Operations.") is read as "Files."
      --  that name (a unit of Files may name it so). A checked unit names
      --  what it calls in full: a use clause ("use Files.Model.Selection",
      --  "use all type") or a renaming of a model unit, or of any unit that
      --  owns a subprogram it is refused, would let that subprogram be
      --  called by a name this check cannot see, so those are refused too.
      --  The window units that dispatch input -- the pointer gestures, the
      --  keyboard's dispatch and the selection's reveal -- are refused what
      --  a dispatch is, and their ancestors (the window layer's parent spec
      --  and body, Files.Application, Files) the use clauses and renamings
      --  that would make a refused subprogram callable bare in them. Each
      --  loop must find what it checks -- enough files, the named input
      --  steps, a list past the controller longer than the model's own --
      --  or the check reports itself broken rather than pass for nothing.
      use Tokens;

      Mutators : Key_Sets.Set;
      --  Every subprogram outside the controller and Interaction that takes
      --  the model "in out", the model's mutators among them.
      Past_Controller : Key_Sets.Set;
      --  Every unit in src/ ("files.refresh"), to read a leading child name.
      Units : Key_Sets.Set;
      --  The window layer's units the last loop saw.
      Window_Units : Key_Sets.Set;
      --  Past_Controller less the steps the event loop, frame, watch and
      --  closing run themselves (Event_Loop_Steps).
      Event_Loop_Refused : Key_Sets.Set;

      --  What the event loop, a frame, the folder watch and closing a
      --  window may call past the controller: the window's polls, the
      --  window layer's own steps (checked where they are), a background
      --  read's step and the watch's re-read, the stateful overlays' frames
      --  and adopting another window's settings. A name ending in "." is a
      --  whole unit.
      Event_Loop_Steps : constant String_List :=
        [To_Unbounded_String ("files.application.window_polls."),
         To_Unbounded_String ("files.application.windows."),
         To_Unbounded_String ("files.application.settings_sharing.adopt_window"),
         To_Unbounded_String ("files.overlays.build_palette_frame"),
         To_Unbounded_String ("files.overlays.build_settings_frame"),
         To_Unbounded_String ("files.overlays.build_regexp_frame"),
         To_Unbounded_String ("files.refresh.advance"),
         To_Unbounded_String ("files.refresh.resume_owed"),
         To_Unbounded_String ("files.operations.refresh_if_changed")];
      --  The window layer's event loop, frame, watch and closing units the
      --  last loop checked.
      Checked_Loop : Natural := 0;
      --  Names written without their Files prefix (Model., Refresh., a bare
      --  subunit's own) that the checked files' scopes resolved to a unit of
      --  Files: a resolver that stopped reading ancestors would leave every
      --  such call unchecked, and this count would fall.
      Resolved_Bare : Natural := 0;
      Resolved_Floor : constant Natural := 500;

      --  What the window's polls (Files.Application.Window_Polls, which the
      --  event loop may call as a whole) may call past the controller: the
      --  model's setters each poll installs an off-thread result with --
      --  folder sizes, host and account samples, Quick Look's decoded
      --  image, the info pane's extra details -- and a tree read's install.
      --  Every one is named: anything else a poll would reach -- an
      --  operation, a refresh started, another model mutator -- is refused.
      Poll_Steps : constant String_List :=
        [To_Unbounded_String ("files.model.folder_sizes.update_scan"),
         To_Unbounded_String ("files.model.folder_sizes.note"),
         To_Unbounded_String ("files.model.folder_sizes.note_progress"),
         To_Unbounded_String ("files.model.folder_sizes.prune_to_selection"),
         To_Unbounded_String ("files.model.folder_sizes.clear"),
         To_Unbounded_String ("files.model.listing_totals.update_scan"),
         To_Unbounded_String ("files.model.listing_totals.retarget"),
         To_Unbounded_String ("files.model.listing_totals.note"),
         To_Unbounded_String ("files.model.listing_totals.note_progress"),
         To_Unbounded_String ("files.model.status_samples.set_volume_space"),
         To_Unbounded_String ("files.model.status_samples.set_account_name"),
         To_Unbounded_String ("files.model.status_samples.set_name_folding"),
         To_Unbounded_String ("files.model.status_samples.set_host"),
         To_Unbounded_String ("files.model.status_samples.note_account_names_sampled"),
         To_Unbounded_String ("files.model.quick_look.set_image"),
         To_Unbounded_String ("files.model.quick_look.set_full_image"),
         To_Unbounded_String ("files.model.quick_look.set_page"),
         To_Unbounded_String ("files.model.quick_look.set_held_text"),
         To_Unbounded_String ("files.model.quick_look.set_line_count"),
         To_Unbounded_String ("files.model.quick_look.set_no_picture"),
         To_Unbounded_String ("files.model.playback.set_info"),
         To_Unbounded_String ("files.model.pasting.set_bytes_total"),
         To_Unbounded_String ("files.model.playback.set_report"),
         To_Unbounded_String ("files.model.playback.set_film_size"),
         To_Unbounded_String ("files.model.quick_look.add_text"),
         To_Unbounded_String ("files.model.info_pane.set_selected_item_extra"),
         To_Unbounded_String ("files.model.info_pane.set_checksum"),
         To_Unbounded_String ("files.model.network.set_connection"),
         To_Unbounded_String ("files.model.command_palette.set_archive_names"),
         To_Unbounded_String ("files.model.command_palette.set_comparison"),
         To_Unbounded_String ("files.model.handover.set_outcome"),
         To_Unbounded_String ("files.model.media_details.retarget"),
         To_Unbounded_String ("files.model.media_details.note"),
         To_Unbounded_String ("files.model.printing.set_answer"),
         To_Unbounded_String ("files.model.printing.set_outcome"),
         --  What the trash let go of by its age, for the stored paths to follow.
         To_Unbounded_String ("files.model.recent.note_path_removed"),
         To_Unbounded_String ("files.model.thumbnails.attach_ready"),
         To_Unbounded_String ("files.operations.tree.apply_tree_children")];
      --  Past_Controller less Poll_Steps.
      Poll_Refused : Key_Sets.Set;

      --  What neither the event loop nor a poll may ever be allowed: an
      --  allow list grown to cover any of these (a whole unit, say) lets
      --  the event loop start reads and run operations past the
      --  controller, so the check reports it rather than pass.
      Must_Stay_Refused : constant String_List :=
        [To_Unbounded_String ("files.refresh.start"),
         To_Unbounded_String ("files.refresh.reinstall_listing"),
         To_Unbounded_String ("files.refresh.owe_in_flight"),
         To_Unbounded_String ("files.operations.refresh"),
         To_Unbounded_String ("files.operations.navigation.navigate_home"),
         To_Unbounded_String ("files.operations.trash.delete_selected"),
         To_Unbounded_String ("files.model.set_error")];

      --  A loop that checked fewer files than Floor found what it checks
      --  gone: the check would pass for nothing.
      procedure Require_Checked (Pattern : String; Checked : Natural; Floor : Positive) is
      begin
         if Checked < Floor then
            Report ("Check_Rendering_Model_Reads checked only" & Natural'Image (Checked) & " " & Pattern
                    & " files (expected at least" & Positive'Image (Floor) & "); the file scan is broken");
         end if;
      end Require_Checked;

      --  Adds Unit.Name to Into for every subprogram in the spec at Path
      --  whose parameter list has a Window_Model it may change: "in out",
      --  "aliased in out", "out" (Model.Initialize replaces the whole
      --  model) or an access to one.
      procedure Collect (Path : String; Into : in out Key_Sets.Set) is
         Unit   : constant String := Unit_Of_File (Path);
         Source : constant String := Src_Text (Path);
      begin
         for Mode of String_List'[To_Unbounded_String ("in out"), To_Unbounded_String ("aliased in out"),
                                  To_Unbounded_String ("out"), To_Unbounded_String ("access"),
                                  To_Unbounded_String ("not null access")]
         loop
            for Name of Subprograms_With_Parameter (Source, Mode => To_String (Mode), Type_Name => "window_model")
            loop
               Into.Include (Unit & "." & To_String (Name));
            end loop;
         end loop;
      end Collect;

      --  Whether Name is a model unit: Files.Model or a child of it.
      function Is_Model (Name : String) return Boolean is
        (Name = "files.model" or else Starts_With (Name, "files.model."));

      --  Name spelled out in full as the checked unit Unit sees it
      --  (Resolved_In_Scope): a scope holds it when it is a subprogram past
      --  the controller there, or its head is a unit there. A name none of
      --  them holds -- a refused subprogram or a unit of src/ -- is taken as
      --  written.
      function Resolved (Name : String; Unit : String) return String is
         function Holds (Scope, Name : String) return Boolean is
            Dot  : constant Natural := Ada.Strings.Fixed.Index (Name, ".");
            Head : constant String := (if Dot = 0 then Name else Name (Name'First .. Dot - 1));
         begin
            return Past_Controller.Contains (Scope & "." & Name) or else Units.Contains (Scope & "." & Head);
         end Holds;
      begin
         return Resolved_In_Scope (Name, Unit, Holds'Access);
      end Resolved;

      --  Every dotted name in the file at Path that Refused holds (through
      --  the file's own renamings too, For_Each_Resolved_Call), and every
      --  use clause (For_Each_Used_Name) or renaming of a model unit or of a
      --  unit owning one of Refused; Who says whose file it is.
      --  With Uses_Only, only the use clauses and renamings are checked:
      --  for an ancestor whose visibility the checked units inherit, whose
      --  own calls are not a dispatch.
      --  The check of Toks, the source of the unit Unit, each problem
      --  passed to Problem: Check reads a file through it, and the samples
      --  the check is held to before any file are read through it too.
      procedure Check_Tokens
        (Toks      : Token_List;
         Unit      : String;
         Who       : String;
         Refused   : Key_Sets.Set;
         Uses_Only : Boolean;
         Problem   : not null access procedure (Message : String))
      is

         function Resolved (Name : String) return String is (Check_Rendering_Model_Reads.Resolved (Name, Unit));
         --  The units owning a refused subprogram.
         Owners : Key_Sets.Set;

         function Is_Refused_Unit (Name : String) return Boolean is
           (Is_Model (Name) or else Owners.Contains (Name));

         --  Each name a use clause lists: "use A, B;" as well as "use A;",
         --  and "use all type T" too, which makes every primitive of T
         --  visible, mutators included.
         procedure Used (Name : String; First : Positive; All_Type : Boolean) is
            pragma Unreferenced (First, All_Type);
         begin
            if Is_Refused_Unit (Resolved (Name)) then
               Problem (Who & " names what it calls in full, not through ""use " & Name & """");
            end if;
         end Used;

         --  Each name the file spells. A renaming of a refused unit or
         --  subprogram is refused; an object renaming a read's result
         --  ("X : T renames Model.Q.Content_Of (M)") names neither.
         procedure Named (Name : String; Next : Positive) is
            First   : constant Positive := Name_Start (Toks, Next - 1);
            Full    : constant String := Resolved (Name);
            Written : Unbounded_String;
         begin
            if Full /= Name and then not Starts_With (Name, "files.") and then Starts_With (Full, "files.") then
               Resolved_Bare := Resolved_Bare + 1;
            end if;
            if Word_At (Toks, First - 1, "renames") then
               if (Units.Contains (Full) and then Is_Refused_Unit (Full)) or else Refused.Contains (Full) then
                  for Index in First .. Next - 1 loop
                     Append (Written, (if Toks (Index).Kind = Word then To_String (Toks (Index).Text) else "."));
                  end loop;
                  Problem (Who & " names what it calls in full, not through a renaming of " & To_String (Written));
               end if;
            elsif not Uses_Only and then Refused.Contains (Full) then
               Problem (Who & " must not change the model (" & Full & ")");
            end if;
         end Named;
      begin
         for Key of Refused loop
            Owners.Include (Key (Key'First .. Ada.Strings.Fixed.Index (Key, ".", Ada.Strings.Backward) - 1));
         end loop;
         For_Each_Used_Name (Toks, Used'Access);
         For_Each_Resolved_Call (Toks, "", "", Named'Access);
      end Check_Tokens;

      --  The check of the file at Path; With Uses_Only, only its use
      --  clauses and renamings.
      procedure Check (Path : String; Who : String; Refused : Key_Sets.Set; Uses_Only : Boolean := False) is
         procedure Problem (Message : String) is
         begin
            Report (Path & ": " & Message);
         end Problem;
      begin
         Check_Tokens
           (Tokens_Of (Src_Text (Path)), Unit_Of_File (Path), Who, Refused, Uses_Only,
            Problem'Access);
      end Check;

      --  Whether a frame's check flags Text, read as a source of a
      --  rendering unit: what the check is held to before it reads a file.
      function Frame_Flags (Text : String) return Boolean is
         Found : Boolean := False;
         Bare  : constant Natural := Resolved_Bare;

         procedure Problem (Message : String) is
            pragma Unreferenced (Message);
         begin
            Found := True;
         end Problem;
      begin
         Check_Tokens (Tokens_Of (Text), "files.rendering.sample", "a frame", Mutators, False, Problem'Access);
         --  The samples' bare names count toward no floor.
         Resolved_Bare := Bare;
         return Found;
      end Frame_Flags;

      LF : constant Character := ASCII.LF;

      --  What the check must tell apart: a direct mutator call, one written
      --  bare through an ancestor's scope ("Model." in a unit of Files), a
      --  use clause and renamings that would hide one, and a read.
      Samples : constant Guard_Sample_List :=
        [Sample ("Files.Model.Set_Error (Model, Text);", Flagged => True),
         Sample ("Model.Set_Error (Model, Text);", Flagged => True),
         Sample ("use Files.Model.Selection;", Flagged => True),
         Sample ("package S renames Files.Model.Selection;", Flagged => True),
         Sample ("procedure Err (M : in out Window_Model; T : String) renames Files.Model.Set_Error;" & LF
                 & "Err (Model, Text);", Flagged => True),
         Sample ("Path : constant String := Files.Model.Current_Path (Model);", Flagged => False),
         Sample ("Path : constant String := Model.Current_Path (Model);", Flagged => False)];
   begin
      for Item of Src_Files ("*.ads", "Check_Rendering_Model_Reads") loop
         Units.Include (Unit_Of_File (To_String (Item)));
      end loop;
      for Pattern of String_List'[To_Unbounded_String ("files-model.ads"), To_Unbounded_String ("files-model-*.ads")]
      loop
         for Item of Src_Files (To_String (Pattern), "Check_Rendering_Model_Reads") loop
            Collect (To_String (Item), Mutators);
         end loop;
      end loop;
      for Item of Src_Files ("*.ads", "Check_Rendering_Model_Reads") loop
         declare
            Unit : constant String := Unit_Of_File (To_String (Item));
         begin
            if not (Unit = "files.controller" or else Starts_With (Unit, "files.controller.")
                    or else Unit = "files.interaction" or else Starts_With (Unit, "files.interaction."))
            then
               Collect (To_String (Item), Past_Controller);
            end if;
         end;
      end loop;
      Require_Tells_Apart
        ("Check_Rendering_Model_Reads", "sample", Samples, Frame_Flags'Access,
         Flagged_Is => "a change to the model", Quiet_Is => "a read");
      for Key of Past_Controller loop
         declare
            Allowed : Boolean := False;
         begin
            for Step of Event_Loop_Steps loop
               declare
                  Name : constant String := To_String (Step);
               begin
                  Allowed := Allowed
                    or else (if Name (Name'Last) = '.' then Starts_With (Key, Name)
                             and then Ada.Strings.Fixed.Index (Key (Key'First + Name'Length .. Key'Last), ".") = 0
                             else Key = Name);
               end;
            end loop;
            if not Allowed then
               Event_Loop_Refused.Include (Key);
            end if;
         end;
      end loop;
      for Key of Past_Controller loop
         declare
            Allowed : Boolean := False;
         begin
            --  The polls' own subprograms are checked where they are.
            Allowed := Starts_With (Key, "files.application.window_polls.");
            for Step of Poll_Steps loop
               Allowed := Allowed or else Key = To_String (Step);
            end loop;
            if not Allowed then
               Poll_Refused.Include (Key);
            end if;
         end;
      end loop;
      --  A poll step no longer past the controller is a stale entry: its
      --  name changed and the list would allow nothing it names.
      for Step of Poll_Steps loop
         if not Past_Controller.Contains (To_String (Step)) then
            Report ("Check_Rendering_Model_Reads: poll step " & To_String (Step)
                    & " takes no Window_Model to change; Poll_Steps is stale");
         end if;
      end loop;
      for Name of Must_Stay_Refused loop
         if not Past_Controller.Contains (To_String (Name)) then
            Report ("Check_Rendering_Model_Reads: " & To_String (Name)
                    & " takes no Window_Model to change; Must_Stay_Refused is stale");
         elsif not Event_Loop_Refused.Contains (To_String (Name)) then
            Report ("Check_Rendering_Model_Reads: Event_Loop_Steps allows " & To_String (Name)
                    & "; the event loop reaches it only through the controller");
         elsif not Poll_Refused.Contains (To_String (Name)) then
            Report ("Check_Rendering_Model_Reads: Poll_Steps allows " & To_String (Name)
                    & "; a poll reaches it only through the controller");
         end if;
      end loop;
      --  An empty list would make the guard pass vacuously.
      if Natural (Mutators.Length) < 20 then
         Report ("Check_Rendering_Model_Reads found only" & Natural'Image (Natural (Mutators.Length))
                 & " model mutators; the spec scan is broken");
      end if;
      if Natural (Event_Loop_Refused.Length) <= Natural (Mutators.Length) then
         Report ("Check_Rendering_Model_Reads refuses the event loop only" & Natural'Image
                 (Natural (Event_Loop_Refused.Length)) & " subprograms, no more than the model's own mutators; "
                 & "Event_Loop_Steps allows too much");
      end if;
      if Natural (Past_Controller.Length) <= Natural (Mutators.Length) then
         Report ("Check_Rendering_Model_Reads found only" & Natural'Image (Natural (Past_Controller.Length))
                 & " subprograms past the controller, no more than the model's own mutators; the spec scan is broken");
      end if;
      declare
         Checked : Natural := 0;
      begin
         for Item of Src_Files ("files-rendering*.ad?", "Check_Rendering_Model_Reads") loop
            Check (To_String (Item), "a frame", Mutators);
            Checked := Checked + 1;
         end loop;
         Require_Checked ("files-rendering*", Checked, 140);
         Checked := 0;
         for Item of Src_Files ("files-interaction*.ad?", "Check_Rendering_Model_Reads") loop
            Check (To_String (Item), "a dispatch (it goes through Files.Controller)", Past_Controller);
            Checked := Checked + 1;
         end loop;
         Require_Checked ("files-interaction*", Checked, 4);
         --  The window's polls install what the off-thread readers bring
         --  back, through the named setters alone (Poll_Steps).
         Checked := 0;
         for Item of Project_Tools.Files.List_Tree
           (Root & "/src", "files-application-window_polls*.ad?", Generated_Directories)
         loop
            Check (To_String (Item), "the window's polls (they install a reader's result through named setters)",
                   Poll_Refused);
            Checked := Checked + 1;
         end loop;
         Require_Checked ("files-application-window_polls*", Checked, 2);
      end;
      --  A use clause or a renaming in an ancestor of the checked units --
      --  the window layer's parent spec and body, which its subunits see
      --  into, Files.Application and Files -- would make a refused
      --  subprogram callable bare in every one of them, past the name
      --  lookup above; so those are refused there too, though the event
      --  loop's own calls are no dispatch.
      for Name of String_List'[To_Unbounded_String ("files.ads"),
                               To_Unbounded_String ("files-application.ads"),
                               To_Unbounded_String ("files-application.adb"),
                               To_Unbounded_String ("files-application-windows.ads"),
                               To_Unbounded_String ("files-application-windows.adb")]
      loop
         declare
            Path : constant String := Root & "/src/" & To_String (Name);
         begin
            if Ada.Directories.Exists (Path) then
               Check (Path, "an ancestor of the window's input dispatch", Past_Controller, Uses_Only => True);
            else
               Report ("Check_Rendering_Model_Reads: " & To_String (Name) & " is gone; the ancestor list is stale");
            end if;
         end;
      end loop;
      --  The window layer's input -- every key, character, click, drag,
      --  wheel, drop and screen-reader request, and the bookkeeping those
      --  run (grid metrics, type-ahead expiry, the snapshot's regrouping,
      --  the system clipboard) -- places, selects and notes through the
      --  controller too (Controller.Scroll_To, Select_Marquee_Rows,
      --  Reveal_Selection, Note_Key_Repeat, Set_Grid_Metrics, ...). Every
      --  subunit of Files.Application.Windows is that input but drawing a
      --  frame, the smoke scenarios, the folder watch, closing a window
      --  (which releases its jobs) and sharing settings across windows
      --  (Settings_Sharing adopts through the controller), which are no
      --  dispatch. The parent body itself is the event loop -- startup, the
      --  per-window polls and closing -- and keeps no input of its own:
      --  each input step (a key, typed text, a click, a drop) is a subunit,
      --  so a bare call from one input step to another is checked where the
      --  callee is.
      for Item of Src_Files ("files-application-windows*.adb", "Check_Rendering_Model_Reads")
      loop
         declare
            Path : constant String := To_String (Item);
            Unit : constant String := Unit_Of_File (Path);
         begin
            Window_Units.Include (Unit);
            if not (Unit = "files.application.windows"
                    or else Unit = "files.application.windows.poll_window_workers"
                    or else Starts_With (Unit, "files.application.windows.render_window")
                    or else Starts_With (Unit, "files.application.windows.smoke")
                    or else Starts_With (Unit, "files.application.windows.watch")
                    or else Starts_With (Unit, "files.application.windows.release_window")
                    or else Unit = "files.application.windows.share_settings_from")
            then
               Check (Path, "the window's input dispatch (it goes through Files.Controller)", Past_Controller);
            elsif not Starts_With (Unit, "files.application.windows.smoke") then
               --  Drawing a frame, the folder watch, closing a window,
               --  sharing settings and the event loop itself (the parent
               --  body: startup, the polls, closing) are no dispatch: they
               --  run the window's polls, a background read's step and a
               --  job's advance and end (Controller.Advance_Foreground_Job,
               --  Release_Jobs). Past the controller they reach only those
               --  (Event_Loop_Steps); any other subprogram taking the model
               --  "in out" -- an operation, a refresh started, a model
               --  mutator -- is refused them as a dispatch's would be.
               Check (Path, "the window's event loop, frame, watch and closing (they go through the controller "
                      & "and polls)", Event_Loop_Refused);
               Checked_Loop := Checked_Loop + 1;
            end if;
         end;
      end loop;
      Require_Checked ("files-application-windows* event-loop", Checked_Loop, 10);
      if Resolved_Bare < Resolved_Floor then
         Report ("Check_Rendering_Model_Reads resolved only" & Natural'Image (Resolved_Bare)
                 & " names written without their Files prefix (expected at least"
                 & Natural'Image (Resolved_Floor) & "); the name resolution is broken");
      end if;
      Require_Checked ("files-application-windows*", Natural (Window_Units.Length), 45);
      --  The input steps the window must have: none of them checked means
      --  the file scan or the unit names broke, and the check passes for
      --  nothing.
      for Name of String_List'[To_Unbounded_String ("files.application.windows.handle_keyboard"),
                               To_Unbounded_String ("files.application.windows.handle_mouse"),
                               To_Unbounded_String ("files.application.windows.dispatch_click_action"),
                               To_Unbounded_String ("files.application.windows.fire_key")]
      loop
         if not Window_Units.Contains (To_String (Name)) then
            Report ("Check_Rendering_Model_Reads did not check " & To_String (Name)
                    & "; the window's input units are not where it looks");
         end if;
      end loop;
   end Check_Rendering_Model_Reads;
