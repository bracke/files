separate (Check_All.Check_Test_Hook_Disarms)
   procedure Check_Hook_Table is
      Declared : Name_Sets.Set;
      Suffix   : constant String := "-testing.ads";

      function Looks_Like_Arming (Name : String) return Boolean is
        (for some Prefix of Arming_Prefixes => Starts_With (Name, To_String (Prefix)));

      function Paired (Unit, Name : String) return Boolean is
        (for some Item of Hooks => To_String (Item.Unit) = Unit and then To_String (Item.Arm) = Name);

      function Arms_One_Object (Unit, Name : String) return Boolean is
        (for some Item of Per_Object => To_String (Item) = Unit & "." & Name);

      function Leaves_Nothing (Unit, Name : String) return Boolean is
        (for some Item of No_Lasting_State => To_String (Item) = Unit & "." & Name);

      function Is_Disarm (Unit, Name : String) return Boolean is
        (for some Item of Hooks => To_String (Item.Unit) = Unit and then To_String (Item.Disarm) = Name);

      --  Whether the subprogram named at Toks (At_Name) changes nothing
      --  through its parameters (none, or each of mode in): what it
      --  changes, it changes outside them.
      function Writes_Outside (Toks : Token_List; At_Name : Positive) return Boolean is
         Depth : Natural := 0;
      begin
         if not Symbol_At (Toks, At_Name + 1, "(") then
            return True;
         end if;
         for Index in At_Name + 1 .. Toks.Last_Index loop
            if Is_Symbol (Toks (Index), "(") then
               Depth := Depth + 1;
            elsif Is_Symbol (Toks (Index), ")") then
               Depth := Depth - 1;
               exit when Depth = 0;
            elsif Depth = 1
              and then (Is_Word (Toks (Index), "out")
                        or else (Is_Word (Toks (Index), "access")
                                 and then not Word_At (Toks, Index + 1, "procedure")
                                 and then not Word_At (Toks, Index + 1, "function")
                                 and then not Word_At (Toks, Index + 1, "protected")))
            then
               return False;
            end if;
         end loop;
         return True;
      end Writes_Outside;

      --  Whether the body of Name in the Testing body Body_Toks (written
      --  there, not a renaming) also writes state outside its parameters
      --  and its own declarations -- an assignment to an object it does
      --  not declare -- or calls a paired hook's arming procedure.
      --  Whether the ":=" at Toks (At_Assign) gives a declaration its
      --  initial value ("Text : constant String := ...") rather than
      --  assigning to an object.
      function Declares (Toks : Token_List; At_Assign : Positive) return Boolean is
      begin
         for Back in reverse Toks.First_Index .. At_Assign - 1 loop
            if Is_Symbol (Toks (Back), ":") then
               return True;
            end if;
            exit when Is_Symbol (Toks (Back), ";") or else Is_Word (Toks (Back), "begin")
              or else Is_Word (Toks (Back), "then") or else Is_Word (Toks (Back), "else")
              or else Is_Word (Toks (Back), "loop") or else Is_Word (Toks (Back), "declare")
              or else Is_Symbol (Toks (Back), "=>");
         end loop;
         return False;
      end Declares;

      --  Whether the subprogram named at Toks (At_Name) is declared as a
      --  renaming, whose body is elsewhere.
      function Renames_At (Toks : Token_List; At_Name : Positive) return Boolean is
         Depth : Natural := 0;
      begin
         for Index in At_Name + 1 .. Toks.Last_Index loop
            if Is_Symbol (Toks (Index), "(") then
               Depth := Depth + 1;
            elsif Is_Symbol (Toks (Index), ")") then
               --  A parenthesis it did not open: the name was a profile's
               --  inside another declaration's list, no renaming.
               exit when Depth = 0;
               Depth := Depth - 1;
            elsif Depth = 0 and then Is_Word (Toks (Index), "renames") then
               return True;
            elsif Depth = 0 and then (Is_Symbol (Toks (Index), ";") or else Is_Word (Toks (Index), "is")) then
               return False;
            end if;
         end loop;
         return False;
      end Renames_At;

      --  Whether Body_Toks declares Name as a renaming.
      function Renamed_In (Body_Toks : Token_List; Name : String) return Boolean is
      begin
         for Index in Body_Toks.First_Index .. Body_Toks.Last_Index - 1 loop
            if (Is_Word (Body_Toks (Index), "procedure") or else Is_Word (Body_Toks (Index), "function"))
              and then Word_At (Body_Toks, Index + 1, Name)
              and then Renames_At (Body_Toks, Index + 1)
            then
               return True;
            end if;
         end loop;
         return False;
      end Renamed_In;

      function Body_Writes_Outside (Body_Toks : Token_List; Name : String) return Boolean is
         Frames   : Frame_Vectors.Vector;
         Balanced : Boolean;
      begin
         if Body_Toks.Is_Empty then
            return False;
         end if;
         Parse (Body_Toks, Frames, Balanced);
         if not Balanced then
            return True;
         end if;
         for Found of Frames loop
            if Found.Kind = Subprogram and then To_String (Found.Name) = Name and then Found.Body_At > 0 then
               declare
                  Own : Name_Sets.Set;
               begin
                  --  What the subprogram declares, nested subprograms and
                  --  blocks included: its parameters, objects, loop and
                  --  handler names.
                  for Here in Found.Start .. Found.Stop loop
                     if Body_Toks (Here).Kind = Word
                       and then ((Symbol_At (Body_Toks, Here + 1, ":")
                                  and then not Symbol_At (Body_Toks, Here + 2, "="))
                                 or else Symbol_At (Body_Toks, Here + 1, ",")
                                 or else Word_At (Body_Toks, Here - 1, "for")
                                 or else Word_At (Body_Toks, Here - 1, "procedure")
                                 or else Word_At (Body_Toks, Here - 1, "function"))
                     then
                        Own.Include (To_String (Body_Toks (Here).Text));
                     end if;
                  end loop;
                  --  Every statement in it, a nested subprogram's too: an
                  --  object it does not declare assigned, a paired hook
                  --  armed, or a setter called on what it does not own.
                  for Here in Found.Start .. Found.Stop loop
                     if Is_Symbol (Body_Toks (Here), ":=") and then not Declares (Body_Toks, Here) then
                        declare
                           Target : Natural := Here - 1;
                           Level  : Natural := 0;
                        begin
                           --  Back to the target's first word, past
                           --  indexing and selection.
                           while Target > Body_Toks.First_Index loop
                              if Is_Symbol (Body_Toks (Target), ")") then
                                 Level := Level + 1;
                              elsif Is_Symbol (Body_Toks (Target), "(") then
                                 Level := Level - 1;
                              elsif Level = 0 and then Body_Toks (Target).Kind = Word
                                and then not Symbol_At (Body_Toks, Target - 1, ".")
                                and then not Symbol_At (Body_Toks, Target - 1, "(")
                              then
                                 exit;
                              end if;
                              Target := Target - 1;
                           end loop;
                           if Body_Toks (Target).Kind = Word
                             and then not Own.Contains (To_String (Body_Toks (Target).Text))
                           then
                              return True;
                           end if;
                        end;
                     elsif Body_Toks (Here).Kind = Word
                       and then not Symbol_At (Body_Toks, Here - 1, ".")
                       and then (Symbol_At (Body_Toks, Here - 1, ";")
                                 or else Word_At (Body_Toks, Here - 1, "begin")
                                 or else Word_At (Body_Toks, Here - 1, "then")
                                 or else Word_At (Body_Toks, Here - 1, "else")
                                 or else Word_At (Body_Toks, Here - 1, "loop")
                                 or else Symbol_At (Body_Toks, Here - 1, "=>"))
                       and then not Own.Contains (To_String (Body_Toks (Here).Text))
                     then
                        --  A call statement: its last selector a setter
                        --  ("Files.X.Set_Flag (True);") or a hook's
                        --  arming.
                        declare
                           Last : Positive := Here;
                        begin
                           while Symbol_At (Body_Toks, Last + 1, ".")
                             and then Last + 2 <= Body_Toks.Last_Index
                             and then Body_Toks (Last + 2).Kind = Word
                           loop
                              Last := Last + 2;
                           end loop;
                           declare
                              Called : constant String := To_String (Body_Toks (Last).Text);
                           begin
                              if Starts_With (Called, "set_") or else Looks_Like_Arming (Called) then
                                 return True;
                              end if;
                              for Item of Hooks loop
                                 if Called = To_String (Item.Arm) then
                                    return True;
                                 end if;
                              end loop;
                           end;
                        end;
                     end if;
                  end loop;
               end;
               return False;
            end if;
         end loop;
         return False;
      end Body_Writes_Outside;
   begin
      for Spec of Project_Tools.Files.List_Tree (Root & "/tests/tests/src", "*" & Suffix, Generated_Directories) loop
         declare
            Path      : constant String := To_String (Spec);
            Simple    : constant String := Ada.Directories.Simple_Name (Path);
            Stem      : constant String := Simple (Simple'First .. Simple'Last - Suffix'Length);
            --  The unit in full below Files ("files-io-durability" is
            --  "io.durability"): two units ending alike are two units.
            Unit      : constant String :=
              Ada.Strings.Fixed.Translate
                ((if Starts_With (Stem, "files-") then Stem (Stem'First + 6 .. Stem'Last) else Stem),
                 Ada.Strings.Maps.To_Mapping ("-", "."));
            Toks      : constant Token_List := Tokens_Of (Project_Tools.Files.Read_Raw_File (Path));
            Body_Path : constant String := Path (Path'First .. Path'Last - 1) & "b";
            Body_Toks : constant Token_List :=
              (if Ada.Directories.Exists (Body_Path) then Tokens_Of (Project_Tools.Files.Read_Raw_File (Body_Path))
               else Token_Vectors.Empty_Vector);
         begin
            for Index in Toks.First_Index .. Toks.Last_Index - 1 loop
               if (Is_Word (Toks (Index), "procedure") or else Is_Word (Toks (Index), "function"))
                 and then Toks (Index + 1).Kind = Word
                 --  "access function return T" is a parameter's profile.
                 and then not Is_Word (Toks (Index + 1), "return")
               then
                  declare
                     Name       : constant String := To_String (Toks (Index + 1).Text);
                     Procedure_Kind : constant Boolean := Is_Word (Toks (Index), "procedure");
                  begin
                     Declared.Include (Unit & "." & Name);
                     --  A procedure changing nothing through its
                     --  parameters changes state outside them; any
                     --  subprogram whose own body writes an object it does
                     --  not declare, or arms a hook, does too, whatever its
                     --  parameters.
                     if (((Procedure_Kind or else Renames_At (Toks, Index + 1) or else Renamed_In (Body_Toks, Name))
                          and then Looks_Like_Arming (Name))
                         or else (Procedure_Kind and then Writes_Outside (Toks, Index + 1))
                         or else Body_Writes_Outside (Body_Toks, Name))
                       and then not Paired (Unit, Name)
                       and then not Is_Disarm (Unit, Name)
                       and then not Arms_One_Object (Unit, Name)
                       and then not Leaves_Nothing (Unit, Name)
                     then
                        Refuse
                          (Path & ": " & Name & " looks like it arms a test hook (it changes state outside its "
                           & "parameters); pair it with its disarm in check_all's Check_Test_Hook_Disarms, or "
                           & "list it there as arming one object or as leaving nothing armed");
                     end if;
                  end;
               end if;
            end loop;
         end;
      end loop;
      for Item of Hooks loop
         for Name of String_List'[Item.Arm, Item.Disarm] loop
            if not Declared.Contains (To_String (Item.Unit) & "." & To_String (Name)) then
               Refuse
                 ("check_all's Check_Test_Hook_Disarms pairs " & To_String (Item.Arm) & " with "
                  & To_String (Item.Disarm) & ", but no Files." & To_String (Item.Unit)
                  & ".Testing spec in tests/tests/src declares " & To_String (Name));
            end if;
         end loop;
      end loop;
   end Check_Hook_Table;
