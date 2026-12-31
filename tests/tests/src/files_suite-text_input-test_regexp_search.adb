with Ada.Real_Time;
with Ada.Strings.Unbounded;
with Files.Localization;
with Files.Regexp_Search;
with Guikit.Regexp_Builder;
separate (Files_Suite.Text_Input)
   procedure Test_Regexp_Search (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Ada.Strings.Unbounded;
      use Guikit.Regexp_Builder;

      procedure Assert_Said (Expression, Key : String; Position : Natural) is
         Said : constant Verdict := Verdict_Of (Expression, Compiled (Expression));
      begin
         Files_Suite.Support.Assert_Equal (To_String (Said.Key), Key, "what is said of " & Expression);
         Files_Suite.Support.Assert_Equal (Said.Position, Position, "and where, in " & Expression);
         Assert ((if Position = 0 then Files.Localization.Text (Key)
                  else Files.Localization.Text (Key, "position", "1")) /= Key,
                 Key & " is in the catalog");
      end Assert_Said;
   begin
      --  What guikit's helper says of an expression has words in files' catalog.
      Assert_Said ("ab", "regexp.ok", 0);
      Assert_Said ("", "regexp.empty", 0);
      Assert_Said ("ab(c", "regexp.error.group_open", 3);
      Assert_Said ("abc)", "regexp.error.group_close", 4);
      Assert_Said ("a[bc", "regexp.error.class_open", 2);
      Assert_Said ("Gr" & Character'Val (16#C3#) & Character'Val (16#B6#) & "(", "regexp.error.group_open", 4);

      --  Searching a text for one: within its lines, never an empty match,
      --  and given up on where it takes too long.
      declare
         LF     : constant Character := ASCII.LF;
         Search : Files.Regexp_Search.Search := Files.Regexp_Search.Started ("^b*");
         First  : Positive;
         Last   : Natural;
      begin
         Files.Regexp_Search.Next (Search, "abb" & LF & "bb" & LF & "b", 1, First, Last);
         Assert (First = 5 and then Last = 6, "a line's start, past the matches of nothing");
         Files.Regexp_Search.Next (Search, "abb" & LF & "bb" & LF & "b", 7, First, Last);
         Assert (First = 8 and then Last = 8, "then the next line's");
         Files.Regexp_Search.Next (Search, "abb" & LF & "bb" & LF & "b", 9, First, Last);
         Assert (Last < First and then not Search.Cut_Short, "and no more");

         Search := Files.Regexp_Search.Started ("(");
         Files.Regexp_Search.Next (Search, "(", 1, First, Last);
         Assert (Last < First, "a wrong expression matches nothing");

         --  A line too hard for the expression is left out, the next is not.
         declare
            Hard : constant String (1 .. 4_000) := [others => 'a'];
         begin
            Search := Files.Regexp_Search.Started ("(a|aa)*(a|aa)*(a|aa)*b");
            Files.Regexp_Search.Next (Search, Hard & LF & "ab", 1, First, Last);
            Assert (Search.Cut_Short, "the line is left out");
            Assert (First = Hard'Last + 2 and then Last = Hard'Last + 3, "and the match after it found");
         end;

         Search := Files.Regexp_Search.Started ("a");
         Search.Began := Ada.Real_Time."-" (Ada.Real_Time.Clock, Ada.Real_Time.Seconds (5));
         Files.Regexp_Search.Next (Search, "a", 1, First, Last);
         Assert (Last < First and then Search.Cut_Short, "a search that takes too long is cut short");
      end;
   end Test_Regexp_Search;
