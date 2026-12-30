with Ada.Real_Time;
with Ada.Strings.Unbounded;
with Files.Localization;
with Files.Regexp_Builder.Testing;
with Files.Regexp_Search;
with Regexp;
separate (Files_Suite.Text_Input)
   procedure Test_Regexp_Builder (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Ada.Strings.Unbounded;
      use Files.Regexp_Builder;
      use Files.Regexp_Builder.Testing;
      use type Regexp.Compile_Status;

      --  "Übergröße" in UTF-8.
      Umlauts : constant String :=
        Character'Val (16#C3#) & Character'Val (16#9C#) & "bergr" & Character'Val (16#C3#) & Character'Val (16#B6#)
        & Character'Val (16#C3#) & Character'Val (16#9F#) & "e";

      Item : Pattern;

      --  Whether Item's expression matches Name.
      function Fits (Name : String) return Boolean is
         Built       : constant Compilation := Compiled (Expression_Of (Item));
         First, Last : Natural;
      begin
         Assert (Built.Status = Regexp.Compile_Ok, Expression_Of (Item) & " is an expression");
         return Matches (Built.Expression, Name, First, Last);
      end Fits;

      --  One block alone, that is the whole name.
      procedure Put_Alone (Part : Block) is
      begin
         Item := (Where => Whole, others => <>);
         Item.Blocks.Append (Part);
      end Put_Alone;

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
      --  Every kind, however often, as any part of a name, is an expression
      --  that is read back as the same blocks.
      for Kind in Block_Kind loop
         for Form in Date_Form loop
            for Times in Repeat loop
               for Where in Extent loop
                  Item := (Where => Where, others => <>);
                  Item.Blocks.Append
                    (Block'(Kind  => Kind,
                            Text  => To_Unbounded_String (if Kind in Literal | One_Of then "ab" else ""),
                            Form  => (if Kind = Date then Form else Year_First),
                            Times => Times));
                  Item.Blocks.Append (Block'(Text => To_Unbounded_String ("z"), others => <>));
                  declare
                     Expression : constant String := Expression_Of (Item);
                     Again      : Pattern;
                  begin
                     Assert (Compiled (Expression).Status = Regexp.Compile_Ok, Expression & " is an expression");
                     Assert (Read (Expression, Again), Expression & " is read as blocks");
                     Files_Suite.Support.Assert_Equal (Expression_Of (Again), Expression, "the same ones");
                     Assert (Again.Where = Where, Expression & " keeps where it stands");
                  end;
               end loop;
            end loop;
         end loop;
      end loop;

      --  A text is what it says, whatever its characters mean elsewhere.
      Put_Alone ((Text => To_Unbounded_String ("a.b (1)+[x]$^{2}|\*?"), others => <>));
      Assert (Fits ("a.b (1)+[x]$^{2}|\*?") and then not Fits ("axb (1)+[x]$^{2}|\*?"), "a text is taken as it is");

      Put_Alone ((Kind => Letter, Times => Several, others => <>));
      Assert (Fits (Umlauts) and then not Fits ("a1"), "letters are those of any language");
      Put_Alone ((Kind => Digit, Times => Four_Times, others => <>));
      Assert (Fits ("2026") and then not Fits ("202") and then not Fits ("20261"), "four digits are four");
      Put_Alone ((Kind => Date, Form => Day_First, others => <>));
      Assert (Fits ("31.12.2026") and then not Fits ("2026-12-31"), "a date as it is written");
      Put_Alone ((Kind => One_Of, Text => To_Unbounded_String ("jpg, png"), others => <>));
      Assert (Fits ("jpg") and then Fits ("png") and then not Fits ("gif"), "one of the words");
      Item.Where := Ending;
      Assert (Fits ("bild.png") and then not Fits ("png.txt"), "at the end of the name");
      Item.Where := Beginning;
      Assert (Fits ("png.txt") and then not Fits ("bild.png"), "at its beginning");
      Item.Where := Anywhere;
      Assert (Fits ("a png b"), "or anywhere");

      --  Typed otherwise, no blocks stand for it, and typed so again they do.
      declare
         Draft : Files.Regexp_Builder.Draft := With_Expression ((others => <>), "(a|b)+c{3,7}(?:d|e)*");
      begin
         Assert (not Draft.As_Blocks, "no blocks write that");
         Draft := With_Expression (Draft, "");
         Assert (Draft.As_Blocks and then Draft.Blocks.Blocks.Is_Empty, "an empty one has none");
      end;

      Assert_Said ("ab", "regexp.ok", 0);
      Assert_Said ("", "regexp.empty", 0);
      Assert_Said ("ab(c", "regexp.error.group_open", 3);
      Assert_Said ("abc)", "regexp.error.group_close", 4);
      Assert_Said ("a[bc", "regexp.error.class_open", 2);
      Assert_Said (Umlauts & "(", "regexp.error.group_open", 10);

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

         Search := Files.Regexp_Search.Started ("a");
         Search.Began := Ada.Real_Time."-" (Ada.Real_Time.Clock, Ada.Real_Time.Seconds (5));
         Files.Regexp_Search.Next (Search, "a", 1, First, Last);
         Assert (Last < First and then Search.Cut_Short, "a search that takes too long is cut short");
      end;
   end Test_Regexp_Builder;
