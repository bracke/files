separate (Check_All)
   procedure Check_Test_Subsystem_Coverage is
      --  Whether Code calls a check: Assert, Expect or Require, or a name
      --  made from one and an underscore (Assert_Equal, Assert_Within,
      --  Expect_Refused and the suite's other assertion helpers), qualified
      --  or not, followed by its arguments or ";", and not the name being
      --  declared nor in a context clause. Expected (I), Required_Size,
      --  "with AUnit.Assertions;" and a message are no check, nor is Skip:
      --  a body that only skips checks nothing on any host.
      function Calls_A_Check (Code : String) return Boolean is
         function Declares (At_Name : Positive) return Boolean is
           (At_Name - Code'First >= 10
            and then (Ada.Strings.Fixed.Tail (Code (Code'First .. At_Name - 1), 10) = "procedure "
                      or else Ada.Strings.Fixed.Tail (Code (Code'First .. At_Name - 1), 9) = "function "));

         --  Whether the line holding At_Name is a context clause.
         function In_Context_Clause (At_Name : Positive) return Boolean is
            Start : Positive := At_Name;
         begin
            while Start > Code'First and then Code (Start - 1) /= ASCII.LF loop
               Start := Start - 1;
            end loop;
            while Start < At_Name and then Code (Start) in ' ' | ASCII.HT loop
               Start := Start + 1;
            end loop;
            return (At_Name - Start >= 5 and then Code (Start .. Start + 4) = "with ")
              or else (At_Name - Start >= 4 and then Code (Start .. Start + 3) = "use ");
         end In_Context_Clause;

         --  Whether Word is a check's name.
         function Is_Check_Name (Word : String) return Boolean is
         begin
            for Stem of String_List'[To_Unbounded_String ("Assert"), To_Unbounded_String ("Expect"),
                                     To_Unbounded_String ("Require")]
            loop
               declare
                  Name : constant String := To_String (Stem);
               begin
                  if Word = Name
                    or else (Word'Length > Name'Length + 1
                             and then Word (Word'First .. Word'First + Name'Length) = Name & "_")
                  then
                     return True;
                  end if;
               end;
            end loop;
            return False;
         end Is_Check_Name;

         Index : Positive := Code'First;
      begin
         while Index <= Code'Last loop
            if Is_Identifier_Character (Code (Index))
              and then (Index = Code'First or else not Is_Identifier_Character (Code (Index - 1)))
            then
               declare
                  Stop : Positive := Index;
                  Next : Positive;
               begin
                  while Stop < Code'Last and then Is_Identifier_Character (Code (Stop + 1)) loop
                     Stop := Stop + 1;
                  end loop;
                  Next := Stop + 1;
                  while Next <= Code'Last and then Code (Next) in ' ' | ASCII.LF | ASCII.CR | ASCII.HT loop
                     Next := Next + 1;
                  end loop;
                  if Is_Check_Name (Code (Index .. Stop))
                    and then Next <= Code'Last and then Code (Next) in '(' | ';'
                    and then not Declares (Index)
                    and then not In_Context_Clause (Index)
                  then
                     return True;
                  end if;
                  Index := Stop + 1;
               end;
            else
               Index := Index + 1;
            end if;
         end loop;
         return False;
      end Calls_A_Check;

      function Calls_A_Check_Sample (Text : String) return Boolean is
        (Calls_A_Check (Code_Of (Text, Blank_Strings => True)));

      procedure Require_Tests (Suite : String; Expected : Positive) is
         --  Registrations in code: one commented out is not counted.
         Text  : constant String :=
           Code_Of
             (To_String (Project_Tools.Text.Read_Text_File (Root & "/tests/tests/src/files_suite-" & Suite & ".adb")));
         Count : Natural := 0;
         From  : Natural := Text'First;

         --  A registered test must check something: a body with no Assert
         --  (or a helper named for its Expect/Require) passes always, and so
         --  does one whose only call is a Skip.
         procedure Require_Checks (Routine : String) is
            Unit : constant String :=
              Root & "/tests/tests/src/files_suite-" & Suite & "-"
              & Ada.Characters.Handling.To_Lower (Routine) & ".adb";
            Body_Text : constant String :=
              (if Ada.Directories.Exists (Unit)
               then Code_Of (To_String (Project_Tools.Text.Read_Text_File (Unit)), Blank_Strings => True)
               else Text);
            Start : constant Natural :=
              (if Ada.Directories.Exists (Unit) then Body_Text'First
               else Ada.Strings.Fixed.Index (Body_Text, "procedure " & Routine & " (T"));
            Stop  : constant Natural :=
              (if Start = 0 then 0
               else Ada.Strings.Fixed.Index (Body_Text (Start .. Body_Text'Last), "end " & Routine & ";"));
         begin
            if Start = 0 or else Stop = 0 or else not Calls_A_Check (Body_Text (Start .. Stop)) then
               Report ("the " & Suite & " test " & Routine & " registers but checks nothing");
            end if;
         end Require_Checks;
      begin
         loop
            declare
               At_Name : constant Natural :=
                 Ada.Strings.Fixed.Index (Text (From .. Text'Last), "Register_Routine");
               At_T    : Natural;
               At_Tick : Natural;
            begin
               exit when At_Name = 0;
               Count := Count + 1;
               From := At_Name + 1;
               At_T := Ada.Strings.Fixed.Index (Text (At_Name .. Text'Last), "(T, ");
               At_Tick := (if At_T = 0 then 0 else Ada.Strings.Fixed.Index (Text (At_T .. Text'Last), "'Access"));
               if At_Tick > At_T + 4 then
                  Require_Checks (Text (At_T + 4 .. At_Tick - 1));
               end if;
            end;
         end loop;
         --  Exact, not a floor: a test added without the number moving here
         --  hides the next one lost.
         if Count /= Expected then
            Report ("the " & Suite & " test suite registers" & Natural'Image (Count)
               & " tests, not the" & Positive'Image (Expected) & " expected here");
         end if;
      end Require_Tests;
      type Suite_Count is record
         Suite    : Unbounded_String;
         Expected : Positive;
      end record;

      function Expect (Suite : String; Expected : Positive) return Suite_Count is
        (Suite => To_Unbounded_String (Suite), Expected => Expected);

      type Suite_Counts is array (Positive range <>) of Suite_Count;

      --  The exact counts as of the last change to a suite: a lost test, or
      --  one added without its count moving here, fails.
      Counts : constant Suite_Counts :=
        [Expect ("settings", 55),
         Expect ("startup", 32),
         Expect ("commands", 55),
         Expect ("model", 62),
         Expect ("interaction", 45),
         Expect ("context_menu", 22),
         Expect ("drags", 10),
         Expect ("tree", 21),
         Expect ("keyboard", 21),
         Expect ("text_input", 7),
         Expect ("rendering", 134),
         Expect ("operations", 52),
         Expect ("transfer", 62),
         Expect ("recovery", 66),
         Expect ("history", 45),
         Expect ("trash", 35),
         Expect ("search", 18),
         Expect ("thumbnails", 36),
         Expect ("archives", 10),
         Expect ("info", 38),
         Expect ("names", 19),
         Expect ("refresh", 19),
         Expect ("open_actions", 19)];

      --  The suites files_suite.adb runs: Result.Add_Test (Files_Suite.<Name>.Suite).
      function Registered_Suites return String_List is
         use Tokens;
         Toks : constant Token_List :=
           Tokens_Of (Project_Tools.Files.Read_Raw_File (Root & "/tests/tests/src/files_suite.adb"));

         function From (Start : Positive) return String_List is
         begin
            for Index in Start .. Toks.Last_Index - 6 loop
               if Is_Word (Toks (Index), "add_test") and then Is_Symbol (Toks (Index + 1), "(")
                 and then Is_Word (Toks (Index + 2), "files_suite") and then Is_Symbol (Toks (Index + 3), ".")
                 and then Toks (Index + 4).Kind = Word and then Is_Symbol (Toks (Index + 5), ".")
                 and then Is_Word (Toks (Index + 6), "suite")
               then
                  return Toks (Index + 4).Text & From (Index + 7);
               end if;
            end loop;
            return [1 .. 0 => <>];
         end From;
      begin
         return From (Toks.First_Index);
      end Registered_Suites;

      Suites : constant String_List := Registered_Suites;

      function Counted (Suite : String) return Boolean is
        (for some Item of Counts => To_String (Item.Suite) = Suite);

      function Registered (Suite : String) return Boolean is
        (for some Name of Suites => To_String (Name) = Suite);
   begin
      Require_Tells_Apart
        (Guard      => "Check_Test_Subsystem_Coverage",
         What       => "sample",
         Samples    =>
           [Sample ("Assert (Ok, ""ok"");", True),
            Sample ("AUnit.Assertions.Assert" & ASCII.LF & "  (Ok, ""ok"");", True),
            Sample ("Files_Suite.Support.Assert_Equal (A, B, ""same"");", True),
            Sample ("Expect_Refused (Step);", True),
            Sample ("Expect;", True),
            Sample ("with AUnit.Assertions;" & ASCII.LF & "X := Expected (I);", False),
            Sample ("use AUnit.Assertions;", False),
            Sample ("N := Required_Size (X);", False),
            Sample ("Skip (""Test"", ""no volume"");", False),
            Sample ("procedure Assert_Fits (X : Natural);", False),
            Sample ("Put_Line (""Assert (it)"");", False)],
         Detect     => Calls_A_Check_Sample'Access,
         Flagged_Is => "a check",
         Quiet_Is   => "no check");
      if Suites'Length = 0 then
         Report ("check_all's Check_Test_Subsystem_Coverage finds no suite in tests/tests/src/files_suite.adb");
      end if;
      --  Every suite the run adds has its count here, and every count is a
      --  suite the run adds: a new suite is held to an exact count from its
      --  first test, and a dropped one is not counted on.
      for Name of Suites loop
         if not Counted (To_String (Name)) then
            Report ("the " & To_String (Name) & " test suite is run but has no expected test count in"
                    & " check_all's Check_Test_Subsystem_Coverage");
         end if;
      end loop;
      for Item of Counts loop
         if Registered (To_String (Item.Suite)) then
            Require_Tests (To_String (Item.Suite), Item.Expected);
         else
            Report ("check_all's Check_Test_Subsystem_Coverage counts the " & To_String (Item.Suite)
                    & " test suite, which files_suite.adb no longer runs");
         end if;
      end loop;
   end Check_Test_Subsystem_Coverage;
