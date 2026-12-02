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
      --  a dispatch is.
      use Tokens;

      Mutators : Key_Sets.Set;
      --  Every subprogram outside the controller and Interaction that takes
      --  the model "in out", the model's mutators among them.
      Past_Controller : Key_Sets.Set;
      --  Every unit in src/ ("files.refresh"), to read a leading child name.
      Units : Key_Sets.Set;

      --  Adds Unit.Name to Into for every subprogram in the spec at Path
      --  whose parameter list has a Window_Model "in out".
      procedure Collect (Path : String; Into : in out Key_Sets.Set) is
         Unit : constant String := Unit_Of_File (Path);
      begin
         for Name of Subprograms_With_Parameter
           (Project_Tools.Files.Read_Raw_File (Path), Mode => "in out", Type_Name => "window_model")
         loop
            Into.Include (Unit & "." & To_String (Name));
         end loop;
      end Collect;

      function Starts (Text, Prefix : String) return Boolean is
        (Text'Length >= Prefix'Length and then Text (Text'First .. Text'First + Prefix'Length - 1) = Prefix);

      --  Whether Name is a model unit: Files.Model or a child of it.
      function Is_Model (Name : String) return Boolean is
        (Name = "files.model" or else Starts (Name, "files.model."));

      --  The dotted name starting at From, lower case.
      function Name_At (Toks : Token_List; From : Positive) return String is
         Result : Unbounded_String;
      begin
         for Index in From .. Past_Name_Prefix (Toks, From) loop
            Append (Result, (if Toks (Index).Kind = Word then To_String (Toks (Index).Text) else "."));
         end loop;
         return To_String (Result);
      end Name_At;

      --  Name spelled out in full as the checked unit Unit sees it: a bare
      --  or partly qualified name is looked up in Unit and then in each of
      --  its ancestors, nearest first, as Ada's visibility does ("refresh.
      --  start" in a unit of Files is Files.Refresh.Start; "release_window_
      --  jobs" in a subunit of Files.Application.Windows is that unit's
      --  own). A name none of them holds -- a refused subprogram or a unit
      --  of src/ -- is taken as written.
      function Resolved (Name : String; Unit : String) return String is
         Dot  : constant Natural := Ada.Strings.Fixed.Index (Name, ".");
         Head : constant String := (if Dot = 0 then Name else Name (Name'First .. Dot - 1));
         Last : Natural := Unit'Last;
      begin
         if Head = "files" then
            return Name;
         end if;
         loop
            declare
               Scope : constant String := Unit (Unit'First .. Last);
            begin
               if Past_Controller.Contains (Scope & "." & Name) or else Units.Contains (Scope & "." & Head) then
                  return Scope & "." & Name;
               end if;
            end;
            Last := Ada.Strings.Fixed.Index (Unit (Unit'First .. Last), ".", Ada.Strings.Backward);
            exit when Last = 0;
            Last := Last - 1;
         end loop;
         return Name;
      end Resolved;

      --  Every dotted name in the file at Path that Refused holds, and every
      --  use clause or renaming of a model unit or of a unit owning one of
      --  Refused; Who says whose file it is.
      procedure Check (Path : String; Who : String; Refused : Key_Sets.Set) is
         Toks : constant Token_List := Tokens_Of (Project_Tools.Files.Read_Raw_File (Path));
         Unit : constant String := Unit_Of_File (Path);
         Index : Positive := Toks.First_Index;

         function Resolved (Name : String) return String is (Check_Rendering_Model_Reads.Resolved (Name, Unit));
         --  The units owning a refused subprogram.
         Owners : Key_Sets.Set;

         function Is_Refused_Unit (Name : String) return Boolean is
           (Is_Model (Name) or else Owners.Contains (Name));
      begin
         for Key of Refused loop
            Owners.Include (Key (Key'First .. Ada.Strings.Fixed.Index (Key, ".", Ada.Strings.Backward) - 1));
         end loop;
         while Index <= Toks.Last_Index loop
            if Is_Word (Toks (Index), "use") and then Index < Toks.Last_Index then
               declare
                  First : Positive := Index + 1;
               begin
                  --  "use type T" makes only operators visible; "use all
                  --  type T" makes every primitive of T visible, mutators too.
                  if Is_Word (Toks (First), "type") then
                     First := Toks.Last_Index + 1;
                  elsif Is_Word (Toks (First), "all") and then First + 1 <= Toks.Last_Index
                    and then Is_Word (Toks (First + 1), "type")
                  then
                     First := First + 2;
                  end if;
                  --  Every name the clause lists, "use A, B;" as well as
                  --  "use A;".
                  while First <= Toks.Last_Index and then Toks (First).Kind = Word loop
                     if Is_Refused_Unit (Resolved (Name_At (Toks, First))) then
                        Report (Path & ": " & Who & " names what it calls in full, not through ""use "
                                & Name_At (Toks, First) & """");
                     end if;
                     First := Past_Name_Prefix (Toks, First) + 1;
                     exit when First > Toks.Last_Index or else not Is_Symbol (Toks (First), ",");
                     First := First + 1;
                  end loop;
               end;
               Index := Index + 1;
            elsif Is_Word (Toks (Index), "renames") and then Index < Toks.Last_Index
              and then Toks (Index + 1).Kind = Word
              and then (Is_Refused_Unit (Resolved (Name_At (Toks, Index + 1)))
                        or else Refused.Contains (Resolved (Name_At (Toks, Index + 1))))
            then
               Report (Path & ": " & Who & " names what it calls in full, not through a renaming of "
                       & Name_At (Toks, Index + 1));
               Index := Index + 1;
            elsif Toks (Index).Kind = Word
              and then (Index = Toks.First_Index or else not Is_Symbol (Toks (Index - 1), "."))
            then
               declare
                  Name : constant String := Resolved (Name_At (Toks, Index));
               begin
                  if Refused.Contains (Name) then
                     Report (Path & ": " & Who & " must not change the model (" & Name & ")");
                  end if;
                  Index := Past_Name_Prefix (Toks, Index) + 1;
               end;
            else
               Index := Index + 1;
            end if;
         end loop;
      end Check;
   begin
      for Item of Project_Tools.Files.List_Tree (Root & "/src", "*.ads", Generated_Directories) loop
         Units.Include (Unit_Of_File (To_String (Item)));
      end loop;
      for Pattern of String_List'[To_Unbounded_String ("files-model.ads"), To_Unbounded_String ("files-model-*.ads")]
      loop
         for Item of Project_Tools.Files.List_Tree (Root & "/src", To_String (Pattern), Generated_Directories) loop
            Collect (To_String (Item), Mutators);
         end loop;
      end loop;
      for Item of Project_Tools.Files.List_Tree (Root & "/src", "*.ads", Generated_Directories) loop
         declare
            Unit : constant String := Unit_Of_File (To_String (Item));
         begin
            if not (Unit = "files.controller" or else Starts (Unit, "files.controller.")
                    or else Unit = "files.interaction" or else Starts (Unit, "files.interaction."))
            then
               Collect (To_String (Item), Past_Controller);
            end if;
         end;
      end loop;
      --  An empty list would make the guard pass vacuously.
      if Natural (Mutators.Length) < 20 then
         Report ("Check_Rendering_Model_Reads found only" & Natural'Image (Natural (Mutators.Length))
                 & " model mutators; the spec scan is broken");
      end if;
      for Item of Project_Tools.Files.List_Tree (Root & "/src", "files-rendering*.ad?", Generated_Directories) loop
         Check (To_String (Item), "a frame", Mutators);
      end loop;
      for Item of Project_Tools.Files.List_Tree (Root & "/src", "files-interaction*.ad?", Generated_Directories) loop
         Check (To_String (Item), "a dispatch (it goes through Files.Controller)", Past_Controller);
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
      for Item of Project_Tools.Files.List_Tree (Root & "/src", "files-application-windows*.adb", Generated_Directories)
      loop
         declare
            Path : constant String := To_String (Item);
            Unit : constant String := Unit_Of_File (Path);
         begin
            if not (Unit = "files.application.windows"
                    or else Starts (Unit, "files.application.windows.render_window")
                    or else Starts (Unit, "files.application.windows.smoke")
                    or else Starts (Unit, "files.application.windows.watch")
                    or else Starts (Unit, "files.application.windows.release_window")
                    or else Unit = "files.application.windows.share_settings_from")
            then
               Check (Path, "the window's input dispatch (it goes through Files.Controller)", Past_Controller);
            elsif Unit /= "files.application.windows"
              and then not Starts (Unit, "files.application.windows.smoke")
            then
               --  Drawing a frame, the folder watch, closing a window and
               --  sharing settings are no dispatch: they run the window's
               --  polls, a background read's step and a job's advance and
               --  end (Controller.Advance_Foreground_Job, Release_Jobs). But
               --  none edits the model itself: what they change goes
               --  through those.
               Check (Path, "the window's frame, watch and closing (they go through the controller and polls)",
                      Mutators);
            end if;
         end;
      end loop;
   end Check_Rendering_Model_Reads;
