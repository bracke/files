separate (Check_All)
   procedure Check_AUnit_Test_Registration is
      package Name_Sets is new Ada.Containers.Indefinite_Hashed_Sets
        (Element_Type => String, Hash => Ada.Strings.Hash, Equivalent_Elements => "=");

      procedure Packages_Registered is
      begin
         Project_Tools.AUnit_Checks.Require_Registered_Test_Packages
           (Test_Dir         => Root & "/tests/tests/src",
            Spec_Pattern     => "files_suite-*.ads",
            Suite_Path       => Root & "/tests/tests/src/files_suite.adb",
            Suite_Add_Prefix => "Result.Add_Test (",
            Suite_Add_Suffix => ".Suite)",
            Section_Marker   => "function Suite");
      end Packages_Registered;

      --  The routines a suite body declares as subunits (procedure X ...
      --  is separate;) and those its Register_Routine calls register (the
      --  X of an X'Access among a call's arguments, however the call is
      --  qualified or laid out), as written in Text.
      procedure Routines_Of (Text : String; Declared, Registered : out Name_Sets.Set) is
         use Tokens;
         Toks  : constant Token_List := Tokens_Of (Text);
         Index : Positive := 1;
      begin
         Declared.Clear;
         Registered.Clear;
         while Index <= Toks.Last_Index loop
            if Word_At (Toks, Index, "procedure") and then Index < Toks.Last_Index
              and then Toks (Index + 1).Kind = Word
            then
               declare
                  Name  : constant String := To_String (Toks (Index + 1).Text);
                  At_Is : constant Positive := Past_Parentheses (Toks, Index + 2);
               begin
                  if At_Is <= Toks.Last_Index and then Word_At (Toks, At_Is, "is")
                    and then Word_At (Toks, At_Is + 1, "separate")
                  then
                     Declared.Include (Name);
                  end if;
               end;
            elsif Word_At (Toks, Index, "register_routine") and then Symbol_At (Toks, Index + 1, "(") then
               declare
                  Depth : Natural := 0;
               begin
                  for Inner in Index + 1 .. Toks.Last_Index loop
                     if Symbol_At (Toks, Inner, "(") then
                        Depth := Depth + 1;
                     elsif Symbol_At (Toks, Inner, ")") then
                        Depth := Depth - 1;
                        exit when Depth = 0;
                     elsif Depth = 1 and then Toks (Inner).Kind = Word
                       and then Symbol_At (Toks, Inner + 1, "'") and then Word_At (Toks, Inner + 2, "access")
                     then
                        Registered.Include (To_String (Toks (Inner).Text));
                     end if;
                  end loop;
               end;
            end if;
            Index := Index + 1;
         end loop;
      end Routines_Of;

      --  What Text gets wrong: a routine declared but not registered, or
      --  registered but declared as no subunit of the body; "" when nothing.
      function Mismatches (Text : String) return String is
         Declared, Registered : Name_Sets.Set;
         Result : Unbounded_String;
      begin
         Routines_Of (Text, Declared, Registered);
         for Name of Declared loop
            if not Registered.Contains (Name) then
               Append (Result, " " & Name & " is declared but never registered;");
            end if;
         end loop;
         for Name of Registered loop
            if not Declared.Contains (Name) then
               Append (Result, " " & Name & " is registered but no separate routine of the body;");
            end if;
         end loop;
         return To_String (Result);
      end Mismatches;

      function Flags (Text : String) return Boolean is (Mismatches (Text) /= "");

      LF : constant Character := ASCII.LF;

      Samples : constant Guard_Sample_List :=
        [Sample ("package body S is" & LF
                 & "   procedure Test_A (T : in out Test_Case'Class) is separate;" & LF
                 & "   procedure Register_Tests (T : in out Test) is" & LF & "   begin" & LF
                 & "      AUnit.Test_Cases.Registration.Register_Routine" & LF
                 & "        (T, Test_A'Access, ""a"");" & LF & "   end Register_Tests;" & LF & "end S;",
                 Flagged => False),
         --  Declared at another indentation, and only taken 'Access of
         --  outside a registration: not registered.
         Sample ("package body S is" & LF
                 & "      procedure Check_B" & LF & "        (T : in out Test_Case'Class) is separate;" & LF
                 & "   Kept : constant access procedure := Check_B'Access;" & LF
                 & "   procedure Register_Tests (T : in out Test) is" & LF & "   begin" & LF
                 & "      null;" & LF & "   end Register_Tests;" & LF & "end S;",
                 Flagged => True),
         --  Registered, but no subunit of this body.
         Sample ("package body S is" & LF
                 & "   procedure Register_Tests (T : in out Test) is" & LF & "   begin" & LF
                 & "      Register_Routine (T, Test_C'Access, ""c"");" & LF & "   end Register_Tests;" & LF
                 & "end S;",
                 Flagged => True)];

      Routines : Natural := 0;
   begin
      Guarded (Packages_Registered'Access);
      Require_Tells_Apart
        ("Check_AUnit_Test_Registration", "sample", Samples, Flags'Access,
         Flagged_Is => "a routine left unregistered", Quiet_Is => "every routine registered");
      for Found of Project_Tools.Files.List_Tree (Root & "/tests/tests/src", "files_suite-*.adb", Generated_Directories)
      loop
         declare
            Path : constant String := To_String (Found);
            Text : constant String := To_String (Project_Tools.Text.Read_Text_File (Path));
         begin
            if Ada.Strings.Fixed.Index (Code_Of (Text), "procedure Register_Tests") > 0 then
               declare
                  Declared, Registered : Name_Sets.Set;
                  Wrong : constant String := Mismatches (Text);
               begin
                  Routines_Of (Text, Declared, Registered);
                  Routines := Routines + Natural (Declared.Length);
                  if Wrong /= "" then
                     Report (Path & ":" & Wrong);
                  end if;
               end;
            end if;
         end;
      end loop;
      --  Fewer than this means the scan no longer finds the suite's routines.
      if Routines < 500 then
         Report ("tests/tests/src: only" & Natural'Image (Routines)
                 & " test routines found; update Check_AUnit_Test_Registration");
      end if;
   end Check_AUnit_Test_Registration;
