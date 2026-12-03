with Ada.Containers.Indefinite_Hashed_Maps;

separate (Check_All)
   procedure Check_Test_Only_Api is
      use Tokens;

      package File_Maps is new Ada.Containers.Indefinite_Hashed_Maps
        (Key_Type => String, Element_Type => String, Hash => Ada.Strings.Hash, Equivalent_Keys => "=");

      --  "unit.subprogram", lower case: CLAUDE.md's exceptions.
      Exempt : constant String :=
        "files.file_types.filetype_for_extension" & ASCII.LF
        & "files.file_types.icon_for_filetype" & ASCII.LF
        & "files.leaf_names.length_under";

      Src     : constant String := Root & "/src";
      Sources : constant Project_Tools.Files.Path_List :=
        Project_Tools.Files.List_Tree (Src, "*.ad?", Generated_Directories);

      --  Every unit in src/, one a line.
      function All_Units return String is
         Result : Unbounded_String;
      begin
         for Item of Sources loop
            declare
               Unit : constant String := Unit_Of_File (To_String (Item));
            begin
               if Ada.Strings.Fixed.Tail (To_String (Item), 4) = ".ads" then
                  Append (Result, Unit & ASCII.LF);
               end if;
            end;
         end loop;
         return To_String (Result);
      end All_Units;

      Units       : constant String := All_Units;
      All_Aliases : constant String := Package_Aliases (Units, Ada_Sources);

      package Name_Sets is new Ada.Containers.Indefinite_Hashed_Sets
        (Element_Type => String, Hash => Ada.Strings.Hash, Equivalent_Elements => "=");
      Unit_Set : Name_Sets.Set;

      procedure Add_Unit (Unit : String; Number : Positive) is
         pragma Unreferenced (Number);
      begin
         Unit_Set.Include (Unit);
      end Add_Unit;

      --  Each unit's member a source in src/ resolves to
      --  ("files.commands.contains"), and the simple names of the sources
      --  naming it, one a line. A name counts as named when it is written
      --  qualified (through a package renaming or instance too), made direct
      --  by a use clause, or written bare in a child or subunit of its unit.
      Named_In : File_Maps.Map;
      --  Each unit a type of which another unit derives from, and those
      --  units, one a line: a derived type's inherited operation is called
      --  under the deriving unit's name.
      Derived_In : File_Maps.Map;
      --  Every subprogram a spec in src/ declares, "unit.name", lower case:
      --  a bare word in a child names its nearest ancestor's subprogram of
      --  that name, and no ancestor that declares none.
      Declared : Name_Sets.Set;
      --  Each function a spec in src/ declares, "unit.name", and the last
      --  word of the type it returns ("" when two of its overloads
      --  disagree): an argument that calls it, named in full or resolved to
      --  that unit, is of that type.
      Returns : File_Maps.Map;

      --  The last word of the type named from Toks (From) on, past the modes
      --  and qualifiers before it ("in out", "not null access", "aliased",
      --  "constant"); "" when none follows.
      function Type_Word (Toks : Token_List; From : Positive) return String is
         Spot : Positive := From;
      begin
         while Spot <= Toks.Last_Index
           and then (Is_Word (Toks (Spot), "in") or else Is_Word (Toks (Spot), "out")
                     or else Is_Word (Toks (Spot), "not") or else Is_Word (Toks (Spot), "null")
                     or else Is_Word (Toks (Spot), "access") or else Is_Word (Toks (Spot), "aliased")
                     or else Is_Word (Toks (Spot), "constant"))
         loop
            Spot := Spot + 1;
         end loop;
         if Spot > Toks.Last_Index or else Toks (Spot).Kind /= Word then
            return "";
         end if;
         while Spot + 2 <= Toks.Last_Index and then Is_Symbol (Toks (Spot + 1), ".")
           and then Toks (Spot + 2).Kind = Word
         loop
            Spot := Spot + 2;
         end loop;
         return To_String (Toks (Spot).Text);
      end Type_Word;

      --  How many actual parameters the use whose name ends before Next
      --  passes: counted in a "(" group that follows; 0 when nothing
      --  follows that could be one, an argument of a call among them
      --  ("Foo (Bar)"); -1 (any) when that cannot be told -- a renaming, an
      --  attribute ('Access), a generic's actual ("new G (Bar)").
      function Arity_At (Toks : Token_List; Next : Positive) return Integer is
         Depth : Natural := 0;
         Count : Natural := 1;
         Start : Positive := Next - 1;
      begin
         --  Back to the name's first word.
         while Start - 2 >= Toks.First_Index and then Is_Symbol (Toks (Start - 1), ".") loop
            Start := Start - 2;
         end loop;
         if Start > Toks.First_Index
           and then (Is_Word (Toks (Start - 1), "renames") or else Is_Word (Toks (Start - 1), "new"))
         then
            --  A renaming, or a generic's instance whose actuals are the
            --  generic's own.
            return -1;
         elsif Next > Toks.Last_Index then
            return 0;
         elsif Is_Symbol (Toks (Next), "'") or else Is_Symbol (Toks (Next), "=>") then
            return -1;
         elsif Is_Symbol (Toks (Next), ",") or else Is_Symbol (Toks (Next), ")") then
            --  An argument: a call of it with none ("Foo (Bar)"), unless it
            --  is a generic's actual ("new G (Bar)"), which names the
            --  subprogram itself.
            for Index in reverse Toks.First_Index .. Start - 1 loop
               if Is_Symbol (Toks (Index), ")") or else Is_Symbol (Toks (Index), "]") then
                  Depth := Depth + 1;
               elsif Is_Symbol (Toks (Index), "(") or else Is_Symbol (Toks (Index), "[") then
                  if Depth = 0 then
                     declare
                        Head : Natural := Index - 1;
                     begin
                        while Head >= Toks.First_Index + 2 and then Toks (Head).Kind = Word
                          and then Is_Symbol (Toks (Head - 1), ".")
                        loop
                           Head := Head - 2;
                        end loop;
                        return (if Head > Toks.First_Index and then Toks (Head).Kind = Word
                                  and then Is_Word (Toks (Head - 1), "new")
                                then -1 else 0);
                     end;
                  end if;
                  Depth := Depth - 1;
               end if;
            end loop;
            return 0;
         elsif not Is_Symbol (Toks (Next), "(") then
            return 0;
         end if;
         for Index in Next .. Toks.Last_Index loop
            if Is_Symbol (Toks (Index), "(") or else Is_Symbol (Toks (Index), "[") then
               Depth := Depth + 1;
            elsif Is_Symbol (Toks (Index), ")") or else Is_Symbol (Toks (Index), "]") then
               Depth := Depth - 1;
               exit when Depth = 0;
            elsif Depth = 1 and then Is_Symbol (Toks (Index), ",") then
               Count := Count + 1;
            end if;
         end loop;
         return Count;
      end Arity_At;

      --  What the use whose name ends before Next passes, as a line's
      --  fields: its arity (Arity_At), then the formals it names in named
      --  associations ("base_rows,"), then the type of each positional
      --  argument, as far as this source tells it ("placed_item_layout,,"):
      --  Kind_Of's answer; "" when that cannot be told.
      function Shape_At
        (Toks    : Token_List;
         Next    : Positive;
         Kind_Of : not null access function (First, Last : Positive) return String) return String
      is
         Arity   : constant Integer := Arity_At (Toks, Next);
         Formals : Unbounded_String;
         Kinds   : Unbounded_String;
         Depth   : Natural := 0;
         Start   : Positive;

         --  The argument Toks (First .. Last).
         procedure Argument (First, Last : Natural) is
            Kind : Unbounded_String;
         begin
            if First > Last then
               return;
            end if;
            if Last > First and then Toks (First).Kind = Word and then Is_Symbol (Toks (First + 1), "=>") then
               Append (Formals, To_String (Toks (First).Text) & ",");
               return;
            end if;
            Kind := To_Unbounded_String (Kind_Of (First, Last));
            Append (Kinds, To_String (Kind) & ",");
         end Argument;
      begin
         if Arity > 0 and then Next <= Toks.Last_Index and then Is_Symbol (Toks (Next), "(") then
            Start := Next + 1;
            for Index in Next .. Toks.Last_Index loop
               if Is_Symbol (Toks (Index), "(") or else Is_Symbol (Toks (Index), "[") then
                  Depth := Depth + 1;
               elsif Is_Symbol (Toks (Index), ")") or else Is_Symbol (Toks (Index), "]") then
                  Depth := Depth - 1;
                  if Depth = 0 then
                     Argument (Start, Index - 1);
                     exit;
                  end if;
               elsif Depth = 1 and then Is_Symbol (Toks (Index), ",") then
                  Argument (Start, Index - 1);
                  Start := Index + 1;
               end if;
            end loop;
         end if;
         return Ada.Strings.Fixed.Trim (Arity'Image, Ada.Strings.Both) & ASCII.HT & To_String (Formals)
           & ASCII.HT & To_String (Kinds);
      end Shape_At;

      --  The names and the type words of the parameters the declaration
      --  whose name is at Toks (Name_At) takes, in order, each followed by
      --  ",".
      procedure Formals_Of (Toks : Token_List; Name_At : Positive; Names, Kinds : out Unbounded_String) is
         Depth : Natural := 0;
         Group : Unbounded_String;
         Count : Natural := 0;
      begin
         Names := Null_Unbounded_String;
         Kinds := Null_Unbounded_String;
         if Name_At = Toks.Last_Index or else not Is_Symbol (Toks (Name_At + 1), "(") then
            return;
         end if;
         for Index in Name_At + 1 .. Toks.Last_Index loop
            if Is_Symbol (Toks (Index), "(") then
               Depth := Depth + 1;
            elsif Is_Symbol (Toks (Index), ")") then
               Depth := Depth - 1;
               exit when Depth = 0;
            elsif Depth = 1 and then Toks (Index).Kind = Word and then Index < Toks.Last_Index
              and then (Is_Symbol (Toks (Index + 1), ",") or else Is_Symbol (Toks (Index + 1), ":"))
              and then (Is_Symbol (Toks (Index - 1), "(") or else Is_Symbol (Toks (Index - 1), ",")
                        or else Is_Symbol (Toks (Index - 1), ";"))
            then
               Append (Group, To_String (Toks (Index).Text) & ",");
               Count := Count + 1;
            elsif Depth = 1 and then Is_Symbol (Toks (Index), ":") then
               declare
                  Kind : constant String := Type_Word (Toks, Index + 1);
               begin
                  Append (Names, Group);
                  for Unused in 1 .. Count loop
                     Append (Kinds, Kind & ",");
                  end loop;
                  Group := Null_Unbounded_String;
                  Count := 0;
               end;
            end if;
         end loop;
      end Formals_Of;

      --  The fewest and most actual parameters the declaration whose name
      --  is at Toks (Name_At) takes: its parameters, less those with a
      --  default for the fewest.
      procedure Profile_Range (Toks : Token_List; Name_At : Positive; Least, Most : out Natural) is
         Depth    : Natural := 0;
         Names    : Natural := 1;
         Defaults : Boolean := False;
         In_Type  : Boolean := False;
      begin
         Least := 0;
         Most := 0;
         if Name_At = Toks.Last_Index or else not Is_Symbol (Toks (Name_At + 1), "(") then
            return;
         end if;
         for Index in Name_At + 1 .. Toks.Last_Index loop
            if Is_Symbol (Toks (Index), "(") or else Is_Symbol (Toks (Index), "[") then
               Depth := Depth + 1;
            elsif Is_Symbol (Toks (Index), ")") or else Is_Symbol (Toks (Index), "]") then
               Depth := Depth - 1;
            end if;
            if Depth = 1 and then Is_Symbol (Toks (Index), ",") and then not In_Type then
               Names := Names + 1;
            elsif Depth = 1 and then Is_Symbol (Toks (Index), ":") then
               In_Type := True;
            elsif Depth = 1 and then Is_Symbol (Toks (Index), ":=") then
               Defaults := True;
            end if;
            if (Depth = 1 and then Is_Symbol (Toks (Index), ";")) or else Depth = 0 then
               Most := Most + Names;
               if not Defaults then
                  Least := Least + Names;
               end if;
               Names := 1;
               Defaults := False;
               In_Type := False;
            end if;
            exit when Depth = 0;
         end loop;
      end Profile_Range;

      --  Whether a use passing Arity actual parameters (-1: any) can be a
      --  call of a declaration taking Least .. Most. With Indexed, a use
      --  with parameters of one taking none can index its result (a
      --  function's; the caller says when no overload takes them).
      function Fits (Arity : Integer; Least, Most : Natural; Indexed : Boolean) return Boolean is
        (Arity < 0 or else (Arity >= Least and then Arity <= Most)
         or else (Indexed and then Arity > 0 and then Most = 0));

      --  Whether Toks (Index) starts a subprogram declaration (not a formal
      --  subprogram, nor an access-to-subprogram type).
      function Declares (Toks : Token_List; Index : Positive) return Boolean is
        ((Is_Word (Toks (Index), "procedure") or else Is_Word (Toks (Index), "function"))
         and then Index < Toks.Last_Index
         and then Toks (Index + 1).Kind = Word
         and then (Index = Toks.First_Index
                   or else not (Is_Word (Toks (Index - 1), "access") or else Is_Word (Toks (Index - 1), "with"))));

      --  Whether the declaration at Index overrides an inherited operation:
      --  it is called by dispatching, under its parent type's name.
      function Overrides (Toks : Token_List; Index : Positive) return Boolean is
        (Index > Toks.First_Index
         and then Is_Word (Toks (Index - 1), "overriding")
         and then not (Index - 1 > Toks.First_Index and then Is_Word (Toks (Index - 2), "not")));

      --  Whether the word at Spot names something else than a use of the
      --  subprogram: its own declaration or its end ("end Name;"), a
      --  parameter, component or object of that name (followed by ':'), a
      --  formal in a named association (followed by "=>"), a selected
      --  component (after '.'), or a pragma's argument.
      function Is_No_Use (Toks : Token_List; Spot : Positive) return Boolean is
        ((Spot > Toks.First_Index and then Declares (Toks, Spot - 1))
         or else (Spot > Toks.First_Index and then Is_Word (Toks (Spot - 1), "end"))
         or else (Spot < Toks.Last_Index
                  and then (Is_Symbol (Toks (Spot + 1), ":") or else Is_Symbol (Toks (Spot + 1), "=>")))
         or else (Spot > Toks.First_Index and then Is_Symbol (Toks (Spot - 1), "."))
         or else (Spot >= Toks.First_Index + 3
                  and then Is_Symbol (Toks (Spot - 1), "(")
                  and then Is_Word (Toks (Spot - 3), "pragma")));

      procedure Index_Names (Path : String) is
         File      : constant String := Ada.Directories.Simple_Name (Path);
         Own_Unit  : constant String := Unit_Of_File (Path);
         Toks      : constant Token_List := Tokens_Of (Project_Tools.Files.Read_Raw_File (Path));
         Seen      : File_Maps.Map;

         --  Notes that this file names Name, passing what Shape says
         --  (Shape_At): a line "file<HT>shape".
         procedure Note (Name : String; Shape : String) is
            Line : constant String := File & ASCII.HT & Shape;
         begin
            if Seen.Contains (Name & ASCII.HT & Line) then
               return;
            end if;
            Seen.Insert (Name & ASCII.HT & Line, "");
            if Named_In.Contains (Name) then
               Named_In.Replace (Name, Named_In.Element (Name) & Line & ASCII.LF);
            else
               Named_In.Insert (Name, Line & ASCII.LF);
            end if;
         end Note;

         --  Each unit's member Name reaches: "files.x.f.c" notes "files.x.f"
         --  when Files.X is a unit.
         procedure Note_With_Prefixes (Name : String; Arity : String) is
         begin
            for Index in Name'Range loop
               if Name (Index) = '.' and then Unit_Set.Contains (Name (Name'First .. Index - 1)) then
                  declare
                     Next_Dot : constant Natural :=
                       Ada.Strings.Fixed.Index (Name (Index + 1 .. Name'Last), ".");
                  begin
                     Note (Name (Name'First .. (if Next_Dot = 0 then Name'Last else Next_Dot - 1)), Arity);
                  end;
               end if;
            end loop;
         end Note_With_Prefixes;

         --  The use clauses this source sees but does not write, then the
         --  source itself.
         Seen_Uses : Token_List := Uses_Seen_By (Path);

         --  The words this source declares as an object, a parameter, a
         --  component or a loop or block name ("X, Y : T"), or as a
         --  subprogram of its own: a bare one written here names that, not
         --  an ancestor's subprogram.
         Locals : Name_Sets.Set;

         --  Each word this source declares as an object, a parameter or a
         --  loop parameter, by the subprogram body it is declared in
         --  ("frame:word", the frame the index of the body's first token, 0
         --  outside any), and that type's last word ("" for a loop
         --  parameter, or when that body declares the word twice).
         Types : File_Maps.Map;

         package Index_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Natural);
         --  The subprogram body each token of Seen_Uses lies in (0: none),
         --  and the body each body lies in, by its first token.
         Frame_Of  : Index_Vectors.Vector;
         Parent_Of : Index_Vectors.Vector;

         function Frame_Key (Frame : Natural; Word : String) return String is
           (Ada.Strings.Fixed.Trim (Frame'Image, Ada.Strings.Both) & ":" & Word);

         --  Note Word declared in Frame as of Kind.
         procedure Note_Type (Frame : Natural; Word, Kind : String) is
            Key : constant String := Frame_Key (Frame, Word);
         begin
            if not Types.Contains (Key) then
               Types.Insert (Key, Kind);
            elsif Types.Element (Key) /= Kind then
               Types.Replace (Key, "");
            end if;
         end Note_Type;

         --  Whether Scope declares a subprogram Name.
         function Declares_There (Scope, Name : String) return Boolean is
           (Declared.Contains (Scope & "." & Name));

         --  The type of the argument Seen_Uses (First .. Last), as far as
         --  this source tells it: an object or parameter declared once in
         --  the nearest body around the use that declares the word, or a call
         --  of a function of src/ named in full or resolved through this
         --  unit's scopes; "" when that cannot be told (a word declared
         --  nowhere here, a loop parameter, a function this source declares
         --  itself, one from outside src/).
         function Kind_Of (First, Last : Positive) return String is
            Toks : Token_List renames Seen_Uses;
         begin
            if Toks (First).Kind /= Word then
               return "";
            end if;
            if First = Last then
               declare
                  Word  : constant String := To_String (Toks (First).Text);
                  Frame : Natural := Frame_Of (First);
               begin
                  loop
                     if Types.Contains (Frame_Key (Frame, Word)) then
                        return Types.Element (Frame_Key (Frame, Word));
                     end if;
                     exit when Frame = 0;
                     Frame := Parent_Of (Frame);
                  end loop;
                  return "";
               end;
            end if;
            declare
               Head  : Positive := First;
               Named : Unbounded_String := Toks (First).Text;
            begin
               while Head + 2 <= Last and then Is_Symbol (Toks (Head + 1), ".") and then Toks (Head + 2).Kind = Word
               loop
                  Head := Head + 2;
                  Append (Named, "." & To_String (Toks (Head).Text));
               end loop;
               --  A call ("F (X)", "Files.U.F (X)"), or a function of a unit
               --  named in full ("Files.U.F"); "Step.Field" may be a
               --  record's component, of no type this tells.
               if not ((Head = Last and then Head > First)
                       or else (Head < Last and then Is_Symbol (Toks (Head + 1), "(")
                                and then Past_Parentheses (Toks, Head + 1) = Last + 1))
               then
                  return "";
               end if;
               declare
                  Spelled : constant String := To_String (Named);
                  Full    : constant String :=
                    (if Head = First
                     then (if Locals.Contains (Spelled) then ""
                           else Resolved_In_Scope (Spelled, Own_Unit, Declares_There'Access))
                     elsif Starts_With (Spelled, "files.") then Spelled
                     else "");
               begin
                  if Full /= "" and then Returns.Contains (Full) then
                     return Returns.Element (Full);
                  end if;
                  return "";
               end;
            end;
         end Kind_Of;

         procedure Visit (Name : String; Next : Positive) is
            Last : constant Positive := Next - 1;
         begin
            --  A word written bare that is no use of a subprogram -- its own
            --  declaration, a parameter, component or object, a formal in a
            --  named association, a pragma's argument -- or that names this
            --  source's own declaration of that name.
            if not (Last > Seen_Uses.First_Index and then Is_Symbol (Seen_Uses (Last - 1), "."))
              and then (Is_No_Use (Seen_Uses, Last) or else Locals.Contains (To_String (Seen_Uses (Last).Text)))
            then
               return;
            end if;
            declare
               Arity : constant String := Shape_At (Seen_Uses, Next, Kind_Of'Access);
            begin
               Note_With_Prefixes (Name, Arity);
               if Ada.Strings.Fixed.Index (Name, ".") = 0 then
                  --  A bare word names the nearest of this unit and its
                  --  ancestors that declares a subprogram of that name; one
                  --  none declares (a use-visible unit's outside src/, say
                  --  Unbounded_String's Append) names no ancestor's. It may
                  --  name an operation this unit's type inherits.
                  Note_With_Prefixes (Own_Unit & "." & Name, Arity);
                  declare
                     Full : constant String := Resolved_In_Scope (Name, Own_Unit, Declares_There'Access);
                  begin
                     if Full /= Name then
                        Note_With_Prefixes (Full, Arity);
                     end if;
                  end;
               else
                  --  A child or subunit sees its ancestors' names directly.
                  for Index in Own_Unit'Range loop
                     if Own_Unit (Index) = '.' then
                        Note_With_Prefixes (Own_Unit (Own_Unit'First .. Index - 1) & "." & Name, Arity);
                     end if;
                  end loop;
                  Note_With_Prefixes (Own_Unit & "." & Name, Arity);
               end if;
            end;
         end Visit;
      begin
         Seen_Uses.Append (Toks);
         for Index in Toks.First_Index .. Toks.Last_Index loop
            if Declares (Toks, Index) then
               Locals.Include (To_String (Toks (Index + 1).Text));
            end if;
         end loop;
         for Index in Toks.First_Index + 1 .. Toks.Last_Index loop
            if Is_Symbol (Toks (Index), ":") and then Toks (Index - 1).Kind = Word then
               declare
                  Spot : Natural := Index - 1;
               begin
                  loop
                     Locals.Include (To_String (Toks (Spot).Text));
                     exit when Spot < Toks.First_Index + 2
                       or else not Is_Symbol (Toks (Spot - 1), ",")
                       or else Toks (Spot - 2).Kind /= Word;
                     Spot := Spot - 2;
                  end loop;
               end;
            end if;
         end loop;
         --  The subprogram bodies Seen_Uses holds, and what each declares.
         declare
            Stack : Index_Vectors.Vector;
            Names : File_Maps.Map;

            function Opens_Body (At_Index : Positive) return Boolean is
               Depth : Natural := 0;
            begin
               for Here in At_Index + 2 .. Seen_Uses.Last_Index loop
                  if Is_Symbol (Seen_Uses (Here), "(") then
                     Depth := Depth + 1;
                  elsif Is_Symbol (Seen_Uses (Here), ")") then
                     Depth := Depth - 1;
                  elsif Depth = 0 and then Is_Symbol (Seen_Uses (Here), ";") then
                     return False;
                  elsif Depth = 0 and then Is_Word (Seen_Uses (Here), "is") then
                     return Here < Seen_Uses.Last_Index
                       and then not (Is_Word (Seen_Uses (Here + 1), "new")
                                     or else Is_Word (Seen_Uses (Here + 1), "separate")
                                     or else Is_Word (Seen_Uses (Here + 1), "abstract")
                                     or else Is_Word (Seen_Uses (Here + 1), "null")
                                     or else Is_Symbol (Seen_Uses (Here + 1), "(")
                                     or else Is_Symbol (Seen_Uses (Here + 1), "["));
                  end if;
               end loop;
               return False;
            end Opens_Body;
         begin
            for Index in Seen_Uses.First_Index .. Seen_Uses.Last_Index loop
               Frame_Of.Append (if Stack.Is_Empty then 0 else Stack.Last_Element);
               Parent_Of.Append (0);
               if Declares (Seen_Uses, Index) and then Opens_Body (Index) then
                  Parent_Of.Replace_Element (Index, (if Stack.Is_Empty then 0 else Stack.Last_Element));
                  Stack.Append (Index);
                  Names.Include (Natural'Image (Index), To_String (Seen_Uses (Index + 1).Text));
               elsif Is_Word (Seen_Uses (Index), "end") and then not Stack.Is_Empty
                 and then Index < Seen_Uses.Last_Index
                 and then Seen_Uses (Index + 1).Kind = Word
                 and then To_String (Seen_Uses (Index + 1).Text) = Names.Element (Natural'Image (Stack.Last_Element))
               then
                  Stack.Delete_Last;
               end if;
            end loop;
         end;
         for Index in Seen_Uses.First_Index + 1 .. Seen_Uses.Last_Index loop
            if Is_Symbol (Seen_Uses (Index), ":") and then Seen_Uses (Index - 1).Kind = Word then
               declare
                  Spot : Natural := Index - 1;
                  Kind : constant String := Type_Word (Seen_Uses, Index + 1);
               begin
                  loop
                     Note_Type (Frame_Of (Spot), To_String (Seen_Uses (Spot).Text), Kind);
                     exit when Spot < Seen_Uses.First_Index + 2
                       or else not Is_Symbol (Seen_Uses (Spot - 1), ",")
                       or else Seen_Uses (Spot - 2).Kind /= Word;
                     Spot := Spot - 2;
                  end loop;
               end;
            elsif Is_Word (Seen_Uses (Index - 1), "for") and then Seen_Uses (Index).Kind = Word
              and then Index < Seen_Uses.Last_Index
              and then (Is_Word (Seen_Uses (Index + 1), "in") or else Is_Word (Seen_Uses (Index + 1), "of"))
            then
               --  A loop parameter: of no type this tells, and it hides an
               --  object of its name around it.
               Note_Type (Frame_Of (Index), To_String (Seen_Uses (Index).Text), "");
               Note_Type (Frame_Of (Index), To_String (Seen_Uses (Index).Text), "loop");
            end if;
         end loop;
         --  type T is new Unit.Parent ...: Unit's operations are inherited here.
         for Index in Toks.First_Index .. Toks.Last_Index - 1 loop
            if Is_Word (Toks (Index), "new") and then Toks (Index + 1).Kind = Word then
               declare
                  Named : Unbounded_String := Toks (Index + 1).Text;
                  Last  : Positive := Index + 1;
               begin
                  while Last + 2 <= Toks.Last_Index
                    and then Is_Symbol (Toks (Last + 1), ".")
                    and then Toks (Last + 2).Kind = Word
                  loop
                     Append (Named, "." & To_String (Toks (Last + 2).Text));
                     Last := Last + 2;
                  end loop;
                  declare
                     Full : constant String :=
                       Spelled_Out (To_String (Named), Aliases_Seen_By (All_Aliases, Own_Unit));
                     Dot  : constant Natural := Ada.Strings.Fixed.Index (Full, ".", Ada.Strings.Backward);
                  begin
                     if Dot > 0
                       and then Unit_Set.Contains (Full (Full'First .. Dot - 1))
                       and then Full (Full'First .. Dot - 1) /= Own_Unit
                     then
                        declare
                           Parent : constant String := Full (Full'First .. Dot - 1);
                        begin
                           if not Derived_In.Contains (Parent) then
                              Derived_In.Insert (Parent, Own_Unit & ASCII.LF);
                           elsif not Has_Line (Derived_In.Element (Parent), Own_Unit) then
                              Derived_In.Replace (Parent, Derived_In.Element (Parent) & Own_Unit & ASCII.LF);
                           end if;
                        end;
                     end if;
                  end;
               end;
            end if;
         end loop;
         For_Each_Resolved_Name (Seen_Uses, Aliases_Seen_By (All_Aliases, Own_Unit), Units, Visit'Access);
      end Index_Names;

      procedure Check_Spec (Path : String) is
         Text  : constant String := Project_Tools.Files.Read_Raw_File (Path);
         Stem  : constant String := Ada.Directories.Base_Name (Path);
         Unit  : constant String := Unit_Of_File (Path);
         --  The library unit's private part starts at a line "private" alone.
         Split : Natural := 0;
         Own   : Unbounded_String := To_Unbounded_String (Stem & ".ads" & ASCII.LF & Stem & ".adb" & ASCII.LF);
      begin
         declare
            Line_Start : Positive := Text'First;
         begin
            for Index in Text'Range loop
               if Text (Index) = ASCII.LF then
                  declare
                     Line : constant String :=
                       Ada.Strings.Fixed.Trim (Text (Line_Start .. Index - 1), Ada.Strings.Right);
                  begin
                     if Line = "private" or else Line = "private" & ASCII.CR then
                        Split := Line_Start;
                        exit;
                     end if;
                  end;
                  Line_Start := Index + 1;
               end if;
            end loop;
         end;
         for Item of Project_Tools.Files.List_Tree (Src, Stem & "-*.adb", Generated_Directories) loop
            if Is_Subunit_Of (To_String (Item), Unit) then
               Append (Own, Ada.Directories.Simple_Name (To_String (Item)) & ASCII.LF);
            end if;
         end loop;
         declare
            Public : constant Token_List :=
              Tokens_Of (Text (Text'First .. (if Split = 0 then Text'Last else Split - 1)));
            Header : Natural := 0;
         begin
            --  Past the unit's own header (a generic's formal part included).
            for Index in Public.First_Index .. Public.Last_Index loop
               if Is_Word (Public (Index), "package") then
                  Header := Index;
                  exit;
               end if;
            end loop;
            if Header = 0 then
               return;
            end if;
            for Index in Header + 1 .. Public.Last_Index loop
               if Declares (Public, Index) and then not Overrides (Public, Index) then
                  declare
                     Name      : constant String := To_String (Public (Index + 1).Text);
                     Full      : constant String := Unit & "." & Name;
                     Uses      : Natural := 0;
                     Elsewhere : Boolean := False;
                     Least, Most : Natural;
                     Formal_Names, Formal_Kinds : Unbounded_String;

                     --  Whether another declaration of Name in this spec's
                     --  visible part takes Arity parameters: a use passing
                     --  them calls that one, not this one's result indexed.
                     function Other_Overload_Takes (Arity : Integer) return Boolean is
                        Other_Least, Other_Most : Natural;
                     begin
                        for Spot in Header + 1 .. Public.Last_Index loop
                           if Spot /= Index and then Declares (Public, Spot)
                             and then To_String (Public (Spot + 1).Text) = Name
                           then
                              Profile_Range (Public, Spot + 1, Other_Least, Other_Most);
                              if Arity >= Other_Least and then Arity <= Other_Most then
                                 return True;
                              end if;
                           end if;
                        end loop;
                        return False;
                     end Other_Overload_Takes;

                     --  A use in another file that can call this declaration:
                     --  one passing as many parameters as it takes, so an
                     --  overload only the suite calls is not kept public by
                     --  its namesake's calls.
                     --  Whether every formal a use names in a named
                     --  association ("a,b,") is one of this declaration's.
                     function Names_Fit (Named : String) return Boolean is
                        From : Positive := Named'First;
                     begin
                        for Spot in Named'Range loop
                           if Named (Spot) = ',' then
                              if Ada.Strings.Fixed.Index
                                   ("," & To_String (Formal_Names), "," & Named (From .. Spot)) = 0
                              then
                                 return False;
                              end if;
                              From := Spot + 1;
                           end if;
                        end loop;
                        return True;
                     end Names_Fit;

                     --  The Position'th of the comma-terminated List, "" past
                     --  its end.
                     function Field (List : String; Position : Positive) return String is
                        From  : Positive := List'First;
                        Count : Natural := 0;
                     begin
                        for Spot in List'Range loop
                           if List (Spot) = ',' then
                              Count := Count + 1;
                              if Count = Position then
                                 return List (From .. Spot - 1);
                              end if;
                              From := Spot + 1;
                           end if;
                        end loop;
                        return "";
                     end Field;

                     --  Whether the positional arguments' known types ("t,,u,")
                     --  rule this declaration out: one argument is of the type
                     --  another overload of Name takes at its place, and not
                     --  of this one's. Types told apart only by a subtype or a
                     --  derivation are never ruled out: only an exact match of
                     --  a sibling's counts.
                     function Ruled_Out (Kinds : String) return Boolean is
                        Position : Natural := 0;
                        From     : Positive := Kinds'First;
                     begin
                        for Spot in Kinds'Range loop
                           if Kinds (Spot) = ',' then
                              Position := Position + 1;
                              declare
                                 Kind : constant String := Kinds (From .. Spot - 1);
                                 Mine : constant String := Field (To_String (Formal_Kinds), Position);
                              begin
                                 if Kind /= "" and then Mine /= "" and then Kind /= Mine then
                                    for Other_Spot in Header + 1 .. Public.Last_Index loop
                                       if Other_Spot /= Index and then Declares (Public, Other_Spot)
                                         and then To_String (Public (Other_Spot + 1).Text) = Name
                                       then
                                          declare
                                             Other_Names, Other_Kinds : Unbounded_String;
                                          begin
                                             Formals_Of (Public, Other_Spot + 1, Other_Names, Other_Kinds);
                                             if Field (To_String (Other_Kinds), Position) = Kind then
                                                return True;
                                             end if;
                                          end;
                                       end if;
                                    end loop;
                                 end if;
                              end;
                              From := Spot + 1;
                           end if;
                        end loop;
                        return False;
                     end Ruled_Out;

                     procedure Other (Line : String; Number : Positive) is
                        pragma Unreferenced (Number);
                        Tab    : constant Natural := Ada.Strings.Fixed.Index (Line, [1 => ASCII.HT]);
                        Second : constant Natural :=
                          Ada.Strings.Fixed.Index (Line (Tab + 1 .. Line'Last), [1 => ASCII.HT]);
                        Third  : constant Natural :=
                          Ada.Strings.Fixed.Index (Line (Second + 1 .. Line'Last), [1 => ASCII.HT]);
                        Arity  : constant Integer := Integer'Value (Line (Tab + 1 .. Second - 1));
                        Named  : constant String := Line (Second + 1 .. Third - 1);
                        Kinds  : constant String := Line (Third + 1 .. Line'Last);
                     begin
                        if not Has_Line (To_String (Own), Line (Line'First .. Tab - 1))
                          and then Fits (Arity, Least, Most,
                                         Indexed => Is_Word (Public (Index), "function")
                                           and then not Other_Overload_Takes (Arity))
                          and then Names_Fit (Named)
                          and then not Ruled_Out (Kinds)
                        then
                           Elsewhere := True;
                        end if;
                     end Other;

                     procedure Inherited (Deriving : String; Number : Positive) is
                        pragma Unreferenced (Number);
                     begin
                        if Named_In.Contains (Deriving & "." & Name) then
                           For_Each_Line (Named_In.Element (Deriving & "." & Name), Other'Access);
                        end if;
                     end Inherited;
                  begin
                     Profile_Range (Public, Index + 1, Least, Most);
                     Formals_Of (Public, Index + 1, Formal_Names, Formal_Kinds);
                     if Named_In.Contains (Full) then
                        For_Each_Line (Named_In.Element (Full), Other'Access);
                     end if;
                     if Derived_In.Contains (Unit) then
                        For_Each_Line (Derived_In.Element (Unit), Inherited'Access);
                     end if;
                     --  The public part's own uses: a generic's actual, a
                     --  default. One in the private part is the unit's own,
                     --  as one in its body is.
                     for Spot in Public.First_Index .. Public.Last_Index loop
                        if Is_Word (Public (Spot), Name) and then not Is_No_Use (Public, Spot) then
                           Uses := Uses + 1;
                        end if;
                     end loop;
                     if not Elsewhere and then Uses = 0 and then not Has_Line (Exempt, Full) then
                        Report (Path & ": " & Name & " is public, but only its own unit and the suite name it;"
                           & " declare it in the private part and reach it through a *.Testing child");
                     end if;
                  end;
               end if;
            end loop;
         end;
      end Check_Spec;
   begin
      For_Each_Line (Units, Add_Unit'Access);
      for Item of Sources loop
         if Ada.Strings.Fixed.Tail (To_String (Item), 4) = ".ads" then
            declare
               Toks : constant Token_List := Tokens_Of (Project_Tools.Files.Read_Raw_File (To_String (Item)));
               Unit : constant String := Unit_Of_File (To_String (Item));
            begin
               for Index in Toks.First_Index .. Toks.Last_Index loop
                  if Declares (Toks, Index) then
                     Declared.Include (Unit & "." & To_String (Toks (Index + 1).Text));
                     if Is_Word (Toks (Index), "function") then
                        declare
                           Name   : constant String := Unit & "." & To_String (Toks (Index + 1).Text);
                           Past   : constant Positive :=
                             (if Index + 2 <= Toks.Last_Index and then Is_Symbol (Toks (Index + 2), "(")
                              then Past_Parentheses (Toks, Index + 2) else Index + 2);
                           Result : constant String :=
                             (if Past < Toks.Last_Index and then Is_Word (Toks (Past), "return")
                              then Type_Word (Toks, Past + 1) else "");
                        begin
                           if not Returns.Contains (Name) then
                              Returns.Insert (Name, Result);
                           elsif Returns.Element (Name) /= Result then
                              Returns.Replace (Name, "");
                           end if;
                        end;
                     end if;
                  end if;
               end loop;
            end;
         end if;
      end loop;
      for Item of Sources loop
         Index_Names (To_String (Item));
      end loop;
      for Item of Sources loop
         if Ada.Strings.Fixed.Tail (To_String (Item), 4) = ".ads" then
            Check_Spec (To_String (Item));
         end if;
      end loop;
   end Check_Test_Only_Api;
