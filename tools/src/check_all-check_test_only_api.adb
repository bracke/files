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
      --  Each record component a spec in src/ declares, "type.component" by
      --  the last word of the record type's name, and the last word of the
      --  component's type ("" when two records of that name disagree): an
      --  argument "X.Component", X of a type this source tells, is of that
      --  type.
      Components : File_Maps.Map;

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
         return Group_Arguments (Toks, Next);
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

      procedure Index_Names (Path : String) is separate;

      procedure Check_Spec (Path : String) is separate;
      --  Note in Components the components of the record whose "record"
      --  is at Toks (At_Record): the type named by the nearest "type" before
      --  it, each "Name[, Name] : Type" up to its "end record".
      procedure Note_Components (Toks : Token_List; At_Record : Positive) is
         Named : Natural := At_Record;
         Depth : Natural := 0;
      begin
         while Named > Toks.First_Index and then not Is_Word (Toks (Named), "type") loop
            Named := Named - 1;
         end loop;
         if not Is_Word (Toks (Named), "type") or else Named = Toks.Last_Index then
            return;
         end if;
         for Index in At_Record + 1 .. Toks.Last_Index loop
            exit when Is_Word (Toks (Index), "end") and then Word_At (Toks, Index + 1, "record");
            if Is_Symbol (Toks (Index), "(") then
               Depth := Depth + 1;
            elsif Is_Symbol (Toks (Index), ")") then
               Depth := Depth - 1;
            elsif Depth = 0 and then Is_Symbol (Toks (Index), ":") and then Toks (Index - 1).Kind = Word then
               declare
                  Kind : constant String := Type_Word (Toks, Index + 1);
                  Spot : Natural := Index - 1;
               begin
                  loop
                     declare
                        Key : constant String :=
                          To_String (Toks (Named + 1).Text) & "." & To_String (Toks (Spot).Text);
                     begin
                        if not Components.Contains (Key) then
                           Components.Insert (Key, Kind);
                        elsif Components.Element (Key) /= Kind then
                           Components.Replace (Key, "");
                        end if;
                     end;
                     exit when Spot < Toks.First_Index + 2
                       or else not Is_Symbol (Toks (Spot - 1), ",")
                       or else Toks (Spot - 2).Kind /= Word;
                     Spot := Spot - 2;
                  end loop;
               end;
            end if;
         end loop;
      end Note_Components;
   begin
      For_Each_Line (Units, Add_Unit'Access);
      for Item of Sources loop
         if Ada.Strings.Fixed.Tail (To_String (Item), 4) = ".ads" then
            declare
               Toks : constant Token_List := Tokens_Of (Project_Tools.Files.Read_Raw_File (To_String (Item)));
               Unit : constant String := Unit_Of_File (To_String (Item));
            begin
               for Index in Toks.First_Index .. Toks.Last_Index loop
                  if Is_Word (Toks (Index), "record") and then not Word_At (Toks, Index - 1, "end")
                    and then not Word_At (Toks, Index - 1, "null")
                  then
                     Note_Components (Toks, Index);
                  end if;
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
