separate (Check_All)
   procedure Check_Refused_Is_Not_Absent is
      --  Exists and Entry_Exists answer "not there" when the host refuses
      --  the lookup, so a decision built on either can take a refusal for
      --  absence. Files.IO.Fs_Primitives.Entry_Is_Absent tells the two apart.
      --  Read as tokens, so a call split over lines or written positively
      --  ("if Exists then keep else forget") is seen as well as a negated one.

      --  Every body in src, subunits too: in each, every Exists /
      --  Entry_Exists call carries a "--  refusal-safe: <why>" comment on its
      --  line or in the comment block just above it, saying why a refusal
      --  cannot lose anything there. A list of guarded units left out the
      --  ones nobody thought of, and those were where a refusal was taken
      --  for absence.

      --  Hostkit.Fs.Kind_Of, which those two stand on, answers Missing_Entry
      --  for a refused lookup too: a decision read off it -- a comparison
      --  with Missing_Entry, or a case arm for it -- needs the same comment.
      --  (Is_Link's False is a kind -- no link -- not an absence, and asks
      --  nothing more of the caller.)

      Annotation : constant String := "--  refusal-safe:";

      function Is_Existence_Name (Item : Tokens.Token) return Boolean is
        (Tokens.Is_Word (Item, "exists") or else Tokens.Is_Word (Item, "entry_exists"));

      function Line_Image (Line : Positive) return String is
        (Ada.Strings.Fixed.Trim (Positive'Image (Line), Ada.Strings.Left));

      --  No second name for Exists or Entry_Exists anywhere in src: a
      --  renaming hides the calls from the rule below.
      procedure Check_Renamings (Path : String) is
         Toks : constant Tokens.Token_List :=
           Tokens.Tokens_Of (To_String (Project_Tools.Text.Read_Text_File (Path)));
      begin
         for Index in 1 .. Toks.Last_Index loop
            if Tokens.Is_Word (Toks (Index), "renames") and then Index < Toks.Last_Index then
               declare
                  Name_Last : constant Positive := Tokens.Past_Name_Prefix (Toks, Index + 1);
               begin
                  if Name_Last > Index and then Is_Existence_Name (Toks (Name_Last)) then
                     Report
                       (Path & ":" & Line_Image (Toks (Index).Line)
                        & ": a renaming of " & To_String (Toks (Name_Last).Text)
                        & " hides its calls from the refused-is-not-absent check; call "
                        & "Files.IO.Fs_Primitives.Entry_Is_Absent or Entry_Exists by name");
                  end if;
               end;
            end if;
         end loop;
      end Check_Renamings;

      package Line_Vectors is new Ada.Containers.Indefinite_Vectors (Positive, String);

      --  Each unannotated existence call in Text, its line passed to Found
      --  with the name called.
      procedure Check_Text
        (Text  : String;
         Found : not null access procedure (Line : Positive; Name : String))
      is
         Toks  : constant Tokens.Token_List := Tokens.Tokens_Of (Text);
         Lines : Line_Vectors.Vector;

         procedure Collect (Line : String; Number : Positive) is
            pragma Unreferenced (Number);
         begin
            Lines.Append (Line);
         end Collect;

         function Is_Comment (Line : String) return Boolean is
           (Ada.Strings.Fixed.Index (Ada.Strings.Fixed.Trim (Line, Ada.Strings.Both), "--") = 1);

         --  The call's own line, or the comment block right above it, says
         --  why a refusal is safe there.
         function Annotated (Line : Positive) return Boolean is
            Index : Natural := Line;
         begin
            if Line <= Natural (Lines.Length)
              and then Ada.Strings.Fixed.Index (Lines (Line), Annotation) > 0
            then
               return True;
            end if;
            loop
               Index := Index - 1;
               exit when Index = 0 or else not Is_Comment (Lines (Index));
               if Ada.Strings.Fixed.Index (Lines (Index), Annotation) > 0 then
                  return True;
               end if;
            end loop;
            return False;
         end Annotated;
      begin
         For_Each_Line (Text, Collect'Access);
         for Index in 1 .. Toks.Last_Index loop
            --  Kind_Of's answer read as absence.
            if Tokens.Is_Word (Toks (Index), "missing_entry")
              and then not (Index < Toks.Last_Index and then Tokens.Is_Symbol (Toks (Index + 1), ","))
              and then not (Index > 1 and then Tokens.Is_Symbol (Toks (Index - 1), "("))
              and then not Annotated (Toks (Index).Line)
            then
               Found (Toks (Index).Line, "Kind_Of read as Missing_Entry");
            end if;
            if Is_Existence_Name (Toks (Index))
              and then Index < Toks.Last_Index
              and then Tokens.Is_Symbol (Toks (Index + 1), "(")
              and then (Index = 1
                        or else not (Tokens.Is_Word (Toks (Index - 1), "function")
                                     or else Tokens.Is_Word (Toks (Index - 1), "procedure")))
              and then not Annotated (Toks (Index).Line)
            then
               Found (Toks (Index).Line, To_String (Toks (Index).Text));
            end if;
         end loop;
      end Check_Text;

      --  Every spec and body in src, subunits too: an expression function
      --  in a spec decides as a body does.
      procedure Check_File (Path : String) is
         procedure Found (Line : Positive; Name : String) is
         begin
            Report
              (Path & ":" & Line_Image (Line) & ": " & Name
               & " decides here without saying why a refused lookup cannot lose anything; ask "
               & "Files.IO.Fs_Primitives.Entry_Is_Absent (gone for sure), a kind (Directory_Exists, "
               & "File_Exists), or say why with '" & Annotation & " <why>'");
         end Found;
      begin
         Check_Text (To_String (Project_Tools.Text.Read_Text_File (Path)), Found'Access);
      end Check_File;

      function Flags (Text : String) return Boolean is
         Any : Boolean := False;

         procedure Found (Line : Positive; Name : String) is
            pragma Unreferenced (Line, Name);
         begin
            Any := True;
         end Found;
      begin
         Check_Text (Text, Found'Access);
         return Any;
      end Flags;

      LF : constant Character := ASCII.LF;

      --  What the check must tell apart, checked before any source.
      Samples : constant Guard_Sample_List :=
        [Sample ("function Gone (P : String) return Boolean is" & LF
                 & "  (not Files.IO.Fs_Primitives.Entry_Exists (P));", Flagged => True),
         Sample ("if Ada.Directories.Exists" & LF & "  (Path) then Keep; end if;", Flagged => True),
         Sample ("--  refusal-safe: a refused lookup only skips a cache entry." & LF
                 & "if Ada.Directories.Exists (Path) then Keep; end if;", Flagged => False),
         Sample ("Gone := Files.IO.Fs_Primitives.Entry_Is_Absent (Path);", Flagged => False),
         Sample ("function Exists (P : String) return Boolean;", Flagged => False),
         Sample ("if Hostkit.Fs.Kind_Of (P) = Hostkit.Fs.Missing_Entry then Forget; end if;", Flagged => True),
         Sample ("case Kind_Of (P) is" & LF & "   when Missing_Entry => Forget;" & LF
                 & "   when others => null;" & LF & "end case;", Flagged => True),
         Sample ("--  refusal-safe: a refused lookup raises here, as Ada.Directories.Kind does." & LF
                 & "if Kind_Of (P) = Missing_Entry then raise Name_Error; end if;", Flagged => False),
         Sample ("type Entry_Kind is (Missing_Entry, Directory_Entry);", Flagged => False)];
   begin
      Require_Tells_Apart
        ("Check_Refused_Is_Not_Absent", "sample", Samples, Flags'Access,
         Flagged_Is => "an unannotated existence call", Quiet_Is => "an annotated or decisive one");
      For_Each_Ada_Source (Root & "/src", Check_Renamings'Access);
      for Path of Project_Tools.Files.List_Tree (Root & "/src", "*.ad?", Generated_Directories) loop
         Check_File (To_String (Path));
      end loop;
   end Check_Refused_Is_Not_Absent;
