separate (Check_All.Check_Test_Only_Api.Scan)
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

         --  The type of the object or parameter Word, declared once in
         --  the nearest body around Frame that declares it.
         function Object_Kind (Word : String; Around : Natural) return String is
            Frame : Natural := Around;
         begin
            loop
               if Types.Contains (Frame_Key (Frame, Word)) then
                  return Types.Element (Frame_Key (Frame, Word));
               end if;
               exit when Frame = 0;
               Frame := Parent_Of (Frame);
            end loop;
            return "";
         end Object_Kind;
      begin
         if Toks (First).Kind /= Word then
            return "";
         end if;
         if First = Last then
            return Object_Kind (To_String (Toks (First).Text), Frame_Of (First));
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
            --  A record's component ("Step.Field.Inner"), Step an object
            --  of a record type a spec of src/ declares: the type of the
            --  last component named.
            if Head = Last and then Head > First then
               declare
                  Kind : Unbounded_String :=
                    To_Unbounded_String (Object_Kind (To_String (Toks (First).Text), Frame_Of (First)));
                  Spot : Positive := First + 2;
               begin
                  if Kind /= Null_Unbounded_String and then Kind /= "loop" then
                     loop
                        declare
                           Key : constant String := To_String (Kind) & "." & To_String (Toks (Spot).Text);
                        begin
                           Kind := (if Components.Contains (Key)
                                    then To_Unbounded_String (Components.Element (Key))
                                    else Null_Unbounded_String);
                        end;
                        exit when Kind = Null_Unbounded_String or else Spot = Last;
                        Spot := Spot + 2;
                     end loop;
                     return To_String (Kind);
                  end if;
               end;
            end if;
            --  A call ("F (X)", "Files.U.F (X)"), or a function of a unit
            --  named in full ("Files.U.F").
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
      begin
         for Index in Seen_Uses.First_Index .. Seen_Uses.Last_Index loop
            Frame_Of.Append (if Stack.Is_Empty then 0 else Stack.Last_Element);
            Parent_Of.Append (0);
            if Declares (Seen_Uses, Index) and then Opens_Subprogram_Body (Seen_Uses, Index) then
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
