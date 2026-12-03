separate (Check_All)
   procedure Check_Test_Link_Routing is
      use Tokens;

      procedure Refuse (Message : String) is
      begin
         Report (Message);
      end Refuse;

      package Name_Sets is new Ada.Containers.Indefinite_Hashed_Sets
        (Element_Type => String, Hash => Ada.Strings.Hash, Equivalent_Elements => "=");

      type Depth_List is array (Positive range <>) of Natural;

      type Flag_List is array (Positive range <>) of Boolean;

      --  Which tokens of Toks call Hostkit.Fs.Create_Link or
      --  Create_Hard_Link however they are named: in full, made direct by a
      --  use clause (of Hostkit.Fs, or of a package leading to it), through
      --  a package renaming in the file, or through a subprogram renaming of
      --  one of them (each call of the renaming's own name) -- as the shared
      --  For_Each_Resolved_Call reads them.
      --  Context is what the source sees but does not write -- for a test
      --  subunit, its family's parent body (and the use clauses of the
      --  specs above it): a use clause or renaming written there reaches
      --  the subunit's calls too.
      function Link_Calls (Toks : Token_List; Context : Token_List := Token_Vectors.Empty_Vector) return Flag_List
      is
         Offset   : constant Natural := Natural (Context.Length);
         Combined : constant Token_List := Token_Vectors."&" (Context, Toks);
         Result   : Flag_List (Toks.First_Index .. Natural'Max (Toks.Last_Index, Toks.First_Index)) :=
           [others => False];

         procedure Visit (Name : String; Next : Positive) is
         begin
            if (Name = "hostkit.fs.create_link" or else Name = "hostkit.fs.create_hard_link")
              and then Next - 1 > Offset and then Next - 1 - Offset in Result'Range
            then
               Result (Next - 1 - Offset) := True;
            end if;
         end Visit;
      begin
         For_Each_Resolved_Call (Combined, "", "hostkit.fs", Visit'Access);
         return Result;
      end Link_Calls;

      --  What the source at Path sees but does not write: the use clauses
      --  of its spec and ancestors' specs, and, for a subunit, the whole of
      --  each parent body it is a subunit of (its use clauses and renamings).
      function Context_Of (Path : String) return Token_List is
         Result    : Token_List := Uses_Seen_By (Path);
         Directory : constant String := Ada.Directories.Containing_Directory (Path);
         Stem      : constant String := Ada.Directories.Base_Name (Path);
      begin
         for Index in Stem'Range loop
            if Stem (Index) = '-' then
               declare
                  Body_Of : constant String := Directory & "/" & Stem (Stem'First .. Index - 1) & ".adb";
               begin
                  if Ada.Directories.Exists (Body_Of)
                    and then Is_Subunit_Of (Path, Unit_Of_File (Body_Of))
                  then
                     Result := Token_Vectors."&" (Tokens_Of (Project_Tools.Files.Read_Raw_File (Body_Of)), Result);
                  end if;
               end;
            end if;
         end loop;
         return Result;
      end Context_Of;

      --  Whether Toks (Index) calls a link maker the host may refuse:
      --  Hostkit.Fs.Create_Link or Create_Hard_Link (Calls, however named),
      --  or the suite's Create_Symlink (Files_Suite.Support.Disk's, named
      --  bare or in full).
      function Makes_Link (Toks : Token_List; Calls : Flag_List; Index : Positive) return Boolean is
        (Symbol_At (Toks, Index + 1, "(")
         and then
           (Calls (Index)
            or else
              (Word_At (Toks, Index, "create_symlink")
               and then (not Symbol_At (Toks, Index - 1, ".")
                         or else (Word_At (Toks, Index - 2, "disk") and then Symbol_At (Toks, Index - 3, "."))))));

      --  Whether Toks (Index) says the link was not made: Link_Not_Made, or a
      --  Skip of Files_Suite.Support with its own reason.
      function Routes (Toks : Token_List; Index : Positive) return Boolean is
        (Word_At (Toks, Index, "link_not_made")
         or else (Word_At (Toks, Index, "skip") and then Symbol_At (Toks, Index - 1, ".")
                  and then Word_At (Toks, Index - 2, "support")));

      function Routed_Between (Toks : Token_List; First, Last : Natural) return Boolean is
      begin
         for Index in First .. Natural'Min (Last, Toks.Last_Index) loop
            if Routes (Toks, Index) then
               return True;
            end if;
         end loop;
         return False;
      end Routed_Between;

      --  How deep in parentheses each token is: a statement's own keywords
      --  are at depth 0; an if expression's are not.
      function Depths (Toks : Token_List) return Depth_List is
         Result : Depth_List (Toks.First_Index .. Natural'Max (Toks.Last_Index, Toks.First_Index));
         Depth  : Natural := 0;
      begin
         for Index in Toks.First_Index .. Toks.Last_Index loop
            if Is_Symbol (Toks (Index), ")") and then Depth > 0 then
               Depth := Depth - 1;
            end if;
            Result (Index) := Depth;
            if Is_Symbol (Toks (Index), "(") then
               Depth := Depth + 1;
            end if;
         end loop;
         return Result;
      end Depths;

      --  An if statement's own "if" (not "end if", not an if expression).
      function Opens_If (Toks : Token_List; Depth : Depth_List; Index : Positive) return Boolean is
        (Word_At (Toks, Index, "if") and then Depth (Index) = 0 and then not Word_At (Toks, Index - 1, "end"));

      function Closes_If (Toks : Token_List; Depth : Depth_List; Index : Positive) return Boolean is
        (Word_At (Toks, Index, "end") and then Word_At (Toks, Index + 1, "if") and then Depth (Index) = 0);

      --  The "end" of the "end if" closing the if statement opened at Index.
      function End_Of_If (Toks : Token_List; Depth : Depth_List; Index : Positive) return Natural is
         Open : Natural := 0;
      begin
         for Here in Index .. Toks.Last_Index loop
            if Opens_If (Toks, Depth, Here) then
               Open := Open + 1;
            elsif Closes_If (Toks, Depth, Here) then
               Open := Open - 1;
               if Open = 0 then
                  return Here;
               end if;
            end if;
         end loop;
         return Toks.Last_Index;
      end End_Of_If;

      --  The "if" opening the if statement an "elsif" at Index belongs to.
      function If_Of_Elsif (Toks : Token_List; Depth : Depth_List; Index : Positive) return Positive is
         Closed : Natural := 0;
      begin
         for Here in reverse Toks.First_Index .. Index - 1 loop
            if Closes_If (Toks, Depth, Here) then
               Closed := Closed + 1;
            elsif Opens_If (Toks, Depth, Here) then
               if Closed = 0 then
                  return Here;
               end if;
               Closed := Closed - 1;
            end if;
         end loop;
         return Index;
      end If_Of_Elsif;

      --  Whether Toks (Index) ends one statement or a condition (the "then"
      --  of "and then" and the "else" of "or else" do not).
      function Ends_Statement (Toks : Token_List; Depth : Depth_List; Index : Positive) return Boolean is
        (Depth (Index) = 0
         and then (Is_Symbol (Toks (Index), ";") or else Is_Symbol (Toks (Index), "=>")
                   or else Is_Word (Toks (Index), "begin") or else Is_Word (Toks (Index), "is")
                   or else Is_Word (Toks (Index), "declare") or else Is_Word (Toks (Index), "loop")
                   or else (Is_Word (Toks (Index), "then") and then not Word_At (Toks, Index - 1, "and"))
                   or else (Is_Word (Toks (Index), "else") and then not Word_At (Toks, Index - 1, "or"))));

      --  The "then" ending the condition of the if or elsif at Index.
      function Then_Of (Toks : Token_List; Depth : Depth_List; Index : Positive) return Positive is
      begin
         for Here in Index + 1 .. Toks.Last_Index loop
            if Depth (Here) = 0 and then Is_Word (Toks (Here), "then") and then not Word_At (Toks, Here - 1, "and")
            then
               return Here;
            end if;
         end loop;
         return Toks.Last_Index;
      end Then_Of;

      --  Whether the result held in Name (or passed on from it by a later
      --  assignment) reaches a later if whose branches say the link was not
      --  made.
      function Name_Routed (Toks : Token_List; Depth : Depth_List; Name : String; From : Positive) return Boolean
      is
         Names   : Name_Sets.Set;
         Changed : Boolean := True;
      begin
         Names.Include (Name);
         while Changed loop
            Changed := False;
            for Here in From .. Toks.Last_Index loop
               if Is_Symbol (Toks (Here), ":=") and then Here > Toks.First_Index
                 and then Toks (Here - 1).Kind = Word
                 and then not Names.Contains (To_String (Toks (Here - 1).Text))
               then
                  declare
                     Stop : Positive := Here;
                  begin
                     while Stop < Toks.Last_Index and then not Is_Symbol (Toks (Stop), ";") loop
                        Stop := Stop + 1;
                     end loop;
                     for Inside in Here + 1 .. Stop loop
                        if Toks (Inside).Kind = Word and then Names.Contains (To_String (Toks (Inside).Text)) then
                           Names.Include (To_String (Toks (Here - 1).Text));
                           Changed := True;
                           exit;
                        end if;
                     end loop;
                  end;
               end if;
            end loop;
         end loop;
         for Here in From .. Toks.Last_Index loop
            if Opens_If (Toks, Depth, Here) or else (Word_At (Toks, Here, "elsif") and then Depth (Here) = 0) then
               declare
                  Condition_End : constant Positive := Then_Of (Toks, Depth, Here);
                  Opening       : constant Positive :=
                    (if Word_At (Toks, Here, "elsif") then If_Of_Elsif (Toks, Depth, Here) else Here);
               begin
                  for Inside in Here + 1 .. Condition_End loop
                     if Toks (Inside).Kind = Word and then Names.Contains (To_String (Toks (Inside).Text))
                       and then Routed_Between (Toks, Condition_End, End_Of_If (Toks, Depth, Opening))
                     then
                        return True;
                     end if;
                  end loop;
               end;
            end if;
         end loop;
         return False;
      end Name_Routed;

      --  The line of the first link made in Toks whose failure no test
      --  reports, or 0. A link made in an if condition is reported by a
      --  Link_Not_Made (or a Skip) in that if statement; one whose result is
      --  held in a name, by one in a later if on that name; any other one
      --  (an Assert of it, a result dropped) is not reported at all.
      function Unrouted_Line (Toks : Token_List; Context : Token_List := Token_Vectors.Empty_Vector) return Natural
      is
         Depth : constant Depth_List := Depths (Toks);
         Calls : constant Flag_List := Link_Calls (Toks, Context);
      begin
         for Call in Toks.First_Index .. Toks.Last_Index loop
            if Makes_Link (Toks, Calls, Call) then
               declare
                  Start  : Natural := Call - 1;
                  Assign : Natural := 0;
                  Ok     : Boolean := False;
               begin
                  while Start >= Toks.First_Index and then not Ends_Statement (Toks, Depth, Start) loop
                     if Depth (Start) = 0 and then Is_Symbol (Toks (Start), ":=") then
                        Assign := Start;
                     end if;
                     Start := Start - 1;
                  end loop;
                  Start := Start + 1;
                  if Opens_If (Toks, Depth, Start) then
                     Ok := Routed_Between (Toks, Call, End_Of_If (Toks, Depth, Start));
                  elsif Word_At (Toks, Start, "elsif") then
                     Ok := Routed_Between (Toks, Call, End_Of_If (Toks, Depth, If_Of_Elsif (Toks, Depth, Start)));
                  elsif Assign /= 0 and then Toks (Start).Kind = Word then
                     --  "Name := ..." or "Name : [constant] Boolean := ...".
                     Ok := Name_Routed (Toks, Depth, To_String (Toks (Start).Text), Call);
                  end if;
                  if not Ok then
                     return Toks (Call).Line;
                  end if;
               end;
            end if;
         end loop;
         return 0;
      end Unrouted_Line;

      type Sample is record
         Text    : Unbounded_String;
         Flagged : Boolean;
      end record;

      function Make (Text : String; Flagged : Boolean) return Sample is
        (Text => To_Unbounded_String (Text), Flagged => Flagged);

      type Sample_List is array (Positive range <>) of Sample;

      LF : constant Character := ASCII.LF;

      Samples : constant Sample_List :=
        [Make ("Assert (Hostkit.Fs.Create_Link (Target, Link), ""made"");", Flagged => True),
         Make ("if Hostkit.Fs.Create_Hard_Link (A, B) then" & LF & "   Check;" & LF & "end if;", Flagged => True),
         Make ("Linked := Create_Symlink (A, B);" & LF & "Assert (not Linked or else Kept, ""kept"");",
               Flagged => True),
         Make ("declare" & LF & "   Made : constant Boolean := Files_Suite.Support.Disk.Create_Symlink (A, B);" & LF
               & "   pragma Unreferenced (Made);" & LF & "begin" & LF & "   null;" & LF & "end;",
               Flagged => True),
         Make ("if Hostkit.Fs.Create_Link (A, B) then" & LF & "   Check ((if X then Y else Z));" & LF
               & "end if;" & LF & "if Other then" & LF & "   Link_Not_Made (""T"");" & LF & "end if;",
               Flagged => True),
         Make ("if not Hostkit.Fs.Create_Link (A, B)" & LF & "  and then Hostkit.Fs.Create_Link (C, D)" & LF
               & "then" & LF & "   Files_Suite.Support.Disk.Link_Not_Made (""T"");" & LF & "   return;" & LF
               & "end if;",
               Flagged => False),
         Make ("if Hostkit.Fs.Create_Link (A, B) then" & LF & "   if X then" & LF & "      Y;" & LF & "   end if;"
               & LF & "else" & LF & "   Link_Not_Made (""T"");" & LF & "end if;",
               Flagged => False),
         Make ("Left := Hostkit.Fs.Create_Link (A, B);" & LF & "Right := Left and then Create_Symlink (C, D);" & LF
               & "if Right then" & LF & "   Check;" & LF & "else" & LF & "   Link_Not_Made (""T"");" & LF
               & "end if;",
               Flagged => False),
         Make ("if Files_Suite.Support.Disk.Create_Symlink (A, B) then" & LF & "   Check;" & LF & "else" & LF
               & "   Files_Suite.Support.Skip (""T"", ""the second volume takes no links"");" & LF & "end if;",
               Flagged => False),
         Make ("Mutation := Files.File_System.Create_Hard_Link (A, B);" & LF
               & "Run (Files.Commands.Create_Symlink_Command);",
               Flagged => False),
         Make ("use Hostkit.Fs;" & LF & "Assert (Create_Link (Target, Link), ""made"");", Flagged => True),
         Make ("package Host_Fs renames Hostkit.Fs;" & LF & "Assert (Host_Fs.Create_Hard_Link (A, B), ""made"");",
               Flagged => True),
         Make ("function Make (A, B : String) return Boolean renames Hostkit.Fs.Create_Link;" & LF
               & "Assert (Make (A, B), ""made"");",
               Flagged => True),
         Make ("use Hostkit.Fs;" & LF & "if not Create_Link (A, B) then" & LF
               & "   Files_Suite.Support.Disk.Link_Not_Made (""T"");" & LF & "   return;" & LF & "end if;",
               Flagged => False),
         --  A support unit's wrapper handing the result back is a link made
         --  without saying so where it is made: each wrapper routes its own.
         Make ("function Make_Link (A, B : String) return Boolean is" & LF & "begin" & LF
               & "   return Hostkit.Fs.Create_Link (A, B);" & LF & "end Make_Link;",
               Flagged => True)];

      --  The line of a renaming of Hostkit.Fs.Create_Link or Create_Hard_Link
      --  in Toks (through its own aliases and use clauses), or 0.
      function Renamed_Maker_Line (Toks : Token_List) return Natural is
         Found : Natural := 0;

         procedure Visit (Name : String; Next : Positive) is
            First : constant Positive := Name_Start (Toks, Next - 1);
         begin
            if Found = 0
              and then (Name = "hostkit.fs.create_link" or else Name = "hostkit.fs.create_hard_link")
              and then Word_At (Toks, First - 1, "renames")
            then
               Found := Toks (First).Line;
            end if;
         end Visit;
      begin
         For_Each_Resolved_Name (Toks, Local_Aliases (Toks), "hostkit.fs", Visit'Access);
         return Found;
      end Renamed_Maker_Line;

      Spec_Samples : constant Sample_List :=
        [Make ("package Files_Suite.Support is" & LF
               & "   function Make_Link (A, B : String) return Boolean renames Hostkit.Fs.Create_Link;" & LF
               & "end Files_Suite.Support;", Flagged => True),
         Make ("package Files_Suite.Support is" & LF & "   package Fs renames Hostkit.Fs;" & LF
               & "   function Make_Link (A, B : String) return Boolean renames Fs.Create_Hard_Link;" & LF
               & "end Files_Suite.Support;", Flagged => True),
         Make ("package Files_Suite.Support is" & LF
               & "   function Make_Link (A, B : String) return Boolean;" & LF
               & "end Files_Suite.Support;", Flagged => False)];

      Bodies_Scanned : Natural := 0;
      Specs_Scanned  : Natural := 0;
      Bodies_Floor   : constant := 700;
      Specs_Floor    : constant := 80;

      --  A use clause or renaming in a test family's parent body, read with
      --  the subunit (Context_Of): the bare call is still seen.
      Context_Samples : constant Sample_List :=
        [Make ("use Hostkit.Fs;", Flagged => True),
         Make ("package Host_Fs renames Hostkit.Fs;", Flagged => True),
         Make ("function Make (A, B : String) return Boolean renames Hostkit.Fs.Create_Link;", Flagged => True)];
      Context_Calls : constant array (Context_Samples'Range) of Unbounded_String :=
        [To_Unbounded_String ("Assert (Create_Link (Target, Link), ""made"");"),
         To_Unbounded_String ("Assert (Host_Fs.Create_Hard_Link (A, B), ""made"");"),
         To_Unbounded_String ("Assert (Make (A, B), ""made"");")];
   begin
      for Index in Samples'Range loop
         if (Unrouted_Line (Tokens_Of (To_String (Samples (Index).Text))) /= 0) /= Samples (Index).Flagged then
            Refuse
              ("check_all's Check_Test_Link_Routing no longer tells its sample" & Natural'Image (Index)
               & (if Samples (Index).Flagged then " from a routed link" else " from an unrouted one"));
         end if;
      end loop;

      for Index in Context_Samples'Range loop
         if (Unrouted_Line (Tokens_Of (To_String (Context_Calls (Index))),
                            Tokens_Of (To_String (Context_Samples (Index).Text))) /= 0)
           /= Context_Samples (Index).Flagged
         then
            Refuse
              ("check_all's Check_Test_Link_Routing no longer reads its context sample" & Natural'Image (Index)
               & " (a parent body's use clause or renaming) with the subunit's call");
         end if;
      end loop;

      for Index in Spec_Samples'Range loop
         if (Renamed_Maker_Line (Tokens_Of (To_String (Spec_Samples (Index).Text))) /= 0)
           /= Spec_Samples (Index).Flagged
         then
            Refuse
              ("check_all's Check_Test_Link_Routing no longer tells its spec sample" & Natural'Image (Index)
               & (if Spec_Samples (Index).Flagged then " from a spec without a link maker's renaming"
                  else " from one renaming a link maker"));
         end if;
      end loop;

      --  A spec renaming a link maker hands every caller a link made without
      --  saying so where it is made, and its callers name it through the
      --  spec ("Support.Make_Link"): refused where it is written.
      for Source of
        Project_Tools.Files.List_Tree (Root & "/tests/tests/src", "*.ads", Generated_Directories)
      loop
         declare
            Path : constant String := To_String (Source);
            Line : constant Natural := Renamed_Maker_Line (Tokens_Of (Project_Tools.Files.Read_Raw_File (Path)));
         begin
            Specs_Scanned := Specs_Scanned + 1;
            if Line /= 0 then
               Refuse
                 (Ada.Directories.Simple_Name (Path) & ":" & Ada.Strings.Fixed.Trim (Line'Image, Ada.Strings.Left)
                  & ": a spec renames a link maker the host may refuse; write a wrapper that tests the result"
                  & " and calls Files_Suite.Support.Disk.Link_Not_Made, or call Files_Suite.Support.Disk");
            end if;
         end;
      end loop;

      for Source of
        Project_Tools.Files.List_Tree (Root & "/tests/tests/src", "files_suite-*.adb", Generated_Directories)
      loop
         declare
            Path : constant String := To_String (Source);
            Name : constant String := Ada.Directories.Simple_Name (Path);
         begin
            Bodies_Scanned := Bodies_Scanned + 1;
            --  The disk support makes the links the rest ask for.
            if Name /= "files_suite-support-disk.adb" then
               declare
                  Line : constant Natural :=
                    Unrouted_Line (Tokens_Of (Project_Tools.Files.Read_Raw_File (Path)), Context_Of (Path));
               begin
                  if Line /= 0 then
                     Refuse
                       (Name & ":" & Ada.Strings.Fixed.Trim (Line'Image, Ada.Strings.Left)
                        & ": a link the host may refuse is made without saying so when it is not:"
                        & " test the result and call Files_Suite.Support.Disk.Link_Not_Made (failing on Linux,"
                        & " skipping elsewhere) in that if statement, or in a later one on the name holding it");
                  end if;
               end;
            end if;
         end;
      end loop;
      --  A scan that found too few files checked nothing.
      if Bodies_Scanned < Bodies_Floor or else Specs_Scanned < Specs_Floor then
         Refuse
           ("Check_Test_Link_Routing scanned only" & Natural'Image (Bodies_Scanned) & " test bodies and"
            & Natural'Image (Specs_Scanned) & " specs (expected at least" & Natural'Image (Bodies_Floor) & " and"
            & Natural'Image (Specs_Floor) & "); the file scan is broken");
      end if;
   end Check_Test_Link_Routing;
