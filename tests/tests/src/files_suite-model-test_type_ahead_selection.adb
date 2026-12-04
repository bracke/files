with Files.Model.Selection.Type_Ahead.Testing;
with Files.Item_Lists;
with Files.Preference_Types;
separate (Files_Suite.Model)
   procedure Test_Type_Ahead_Selection (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);

      --  Six-item projection with several names sharing a "d" prefix so the
      --  refine and repeated-letter cycling behaviours are observable.
      function Grid_Items return Files.Items.Item_Vectors.Vector is
         Items : Files.Items.Item_Vectors.Vector;
      begin
         Items.Append (Files.Item_Lists.Make_Item (Root, "delta", Files.Types.Regular_File_Item, "text/plain"));
         Items.Append (Files.Item_Lists.Make_Item (Root, "Doc", Files.Types.Regular_File_Item, "text/plain"));
         Items.Append (Files.Item_Lists.Make_Item (Root, "dune", Files.Types.Regular_File_Item, "text/plain"));
         Items.Append (Files.Item_Lists.Make_Item (Root, "date", Files.Types.Regular_File_Item, "text/plain"));
         Items.Append (Files.Item_Lists.Make_Item (Root, "eagle", Files.Types.Regular_File_Item, "text/plain"));
         return Items;
      end Grid_Items;

      function Grid_Names return Files.Types.String_Vectors.Vector is
         Names : Files.Types.String_Vectors.Vector;
      begin
         for Item of Grid_Items loop
            Names.Append (Item.Name);
         end loop;
         return Names;
      end Grid_Names;

      function New_Grid_Model return Files.Model.Window_Model is
         Model : Files.Model.Window_Model;
      begin
         Files.Model.Initialize
           (Model,
            Directory_Path    => Root,
            Items             => Grid_Items,
            Home_Path         => "/home/test",
            Default_View_Mode => Files.Preference_Types.Small_Icons);
         return Model;
      end New_Grid_Model;

      Model    : Files.Model.Window_Model := New_Grid_Model;
      Result   : Files.Controller.Controller_Result;

      procedure Feed (Text : String) is
      begin
         Result := Files.Controller.Append_Focused_Text (Model, Text);
      end Feed;
   begin
      --  The prefix rules alone, without a model: only printable runs count,
      --  one letter typed over and over (in any case, or a codepoint past
      --  ASCII) collapses to that letter and steps past the selection, and
      --  any other run refines in place.
      declare
         package TA renames Files.Model.Selection.Type_Ahead;
         Accepted : Boolean;
         Prefix   : Unbounded_String;
         Start    : Natural;
         --  "ää", spelled by code point.
         Double_A_Umlaut : constant String :=
           [Character'Val (16#C3#), Character'Val (16#A4#), Character'Val (16#C3#), Character'Val (16#A4#)];
      begin
         Assert (not TA.Testing.Is_Printable_Run ("") and then not TA.Testing.Is_Printable_Run ("a" & ASCII.HT)
                 and then not TA.Testing.Is_Printable_Run ([Character'Val (16#7F#)])
                 and then TA.Testing.Is_Printable_Run ("a b"),
                 "a run is type-ahead input only when every byte is printable");
         Assert (TA.Testing.Is_Repeated_Single_Codepoint ("dD")
                 and then TA.Testing.Is_Repeated_Single_Codepoint (Double_A_Umlaut)
                 and then not TA.Testing.Is_Repeated_Single_Codepoint ("de")
                 and then not TA.Testing.Is_Repeated_Single_Codepoint (""),
                 "one codepoint repeated, in any case, is the cycling gesture");
         Files_Suite.Support.Assert_Equal
           (TA.Testing.First_Codepoint (Double_A_Umlaut), Double_A_Umlaut (1 .. 2),
            "the first codepoint keeps all of its bytes");
         TA.Extend_Prefix ("d", "d", 2, Accepted, Prefix, Start);
         Assert (Accepted and then To_String (Prefix) = "d" and then Start = 3,
                 "a repeated letter collapses to it and steps past the selection");
         TA.Extend_Prefix ("d", "u", 2, Accepted, Prefix, Start);
         Assert (Accepted and then To_String (Prefix) = "du" and then Start = 2,
                 "another letter refines the prefix in place");
         TA.Extend_Prefix ("d", [ASCII.ESC], 2, Accepted, Prefix, Start);
         Assert (not Accepted, "a control byte is no type-ahead input");
      end;

      --  Pure matcher: first item starting with the prefix, case-insensitive.
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Type_Ahead.Testing.Type_Ahead_Target (Grid_Names, "do", 1),
         2,
         "matcher returns the first item starting with the prefix");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Type_Ahead.Testing.Type_Ahead_Target (Grid_Names, "DO", 1),
         2,
         "matcher is case-insensitive");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Type_Ahead.Testing.Type_Ahead_Target (Grid_Names, "z", 1),
         0,
         "matcher returns zero when nothing matches");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Type_Ahead.Testing.Type_Ahead_Target (Grid_Names, "", 1),
         0,
         "matcher returns zero for an empty prefix");
      --  Start-index respected: "d" items sit at 1, 3, 4; scanning from 3 finds 3.
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Type_Ahead.Testing.Type_Ahead_Target (Grid_Names, "d", 3),
         3,
         "matcher honours the start index inclusively");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Type_Ahead.Testing.Type_Ahead_Target (Grid_Names, "d", 5),
         1,
         "matcher wraps around past the end of the projection");

      --  Through the seam with the grid focused (Focus_None): a bare printable
      --  character selects the first matching item.
      Files_Suite.Support.Assert_Equal
        (Files.Model.Focus (Model),
         Files.UI_Types.Focus_None,
         "fresh grid model starts unfocused");
      Feed ("d");
      Files_Suite.Support.Assert_Equal
        (Result.Status,
         Files.Controller.Controller_Selection_Moved,
         "type-ahead reports a moved selection");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Selected_Index (Model),
         1,
         "typing d selects the first d-item (delta)");

      --  A longer prefix refines to the matching item.
      Feed ("u");
      Files_Suite.Support.Assert_Equal (Files.Model.Selection.Selected_Index (Model), 3, "refining to du selects dune");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Type_Ahead_Buffer (Model),
         "du",
         "buffer accumulates the refined prefix");

      --  A non-matching character leaves the selection where it was.
      Feed ("z");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Selected_Index (Model),
         3,
         "a non-matching character keeps the current selection");

      --  Repeated single letter cycles through every item starting with it.
      Model := New_Grid_Model;
      Feed ("d");
      Files_Suite.Support.Assert_Equal (Files.Model.Selection.Selected_Index (Model), 1, "first d selects delta");
      Feed ("d");
      Files_Suite.Support.Assert_Equal (Files.Model.Selection.Selected_Index (Model), 2, "second d cycles to Doc");
      Feed ("d");
      Files_Suite.Support.Assert_Equal (Files.Model.Selection.Selected_Index (Model), 3, "third d cycles to dune");
      Feed ("d");
      Files_Suite.Support.Assert_Equal (Files.Model.Selection.Selected_Index (Model), 4, "fourth d cycles to date");
      Feed ("d");
      Files_Suite.Support.Assert_Equal (Files.Model.Selection.Selected_Index (Model), 1, "fifth d wraps back to delta");

      --  The repeated letter is told case-insensitively in every script, as
      --  the matcher folds (Fold_Case): "Σ" then "σ" cycles on to the next
      --  item starting with it rather than looking for a "Σσ" prefix.
      declare
         --  U+03A3 and U+03C3 in UTF-8.
         Upper_Sigma : constant String := Character'Val (16#CE#) & Character'Val (16#A3#);
         Lower_Sigma : constant String := Character'Val (16#CF#) & Character'Val (16#83#);
         Items : Files.Items.Item_Vectors.Vector;
      begin
         Items.Append (Files.Item_Lists.Make_Item (Root, "alpha", Files.Types.Regular_File_Item, "text/plain"));
         Items.Append
           (Files.Item_Lists.Make_Item (Root, Lower_Sigma & "ema", Files.Types.Regular_File_Item, "text/plain"));
         Items.Append
           (Files.Item_Lists.Make_Item (Root, Upper_Sigma & "akos", Files.Types.Regular_File_Item, "text/plain"));
         Files.Model.Initialize
           (Model,
            Directory_Path    => Root,
            Items             => Items,
            Home_Path         => "/home/test",
            Default_View_Mode => Files.Preference_Types.Small_Icons);
         Feed (Upper_Sigma);
         declare
            First_Sigma : constant Natural := Files.Model.Selection.Selected_Index (Model);
         begin
            Assert (First_Sigma /= 0, "typing a capital sigma selects an item starting with it");
            Feed (Lower_Sigma);
            Assert
              (Files.Model.Selection.Selected_Index (Model) not in 0 | First_Sigma,
               "a capital then a small sigma cycles to the next item starting with it");
         end;
      end;

      --  Reset trigger (arrow key): a fresh keystroke starts a new prefix rather
      --  than extending the stale one.
      Model := New_Grid_Model;
      Feed ("d");
      Feed ("u");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Selected_Index (Model), 3, "du selects dune before the reset");
      Files.Model.Selection.Move (Model, Guikit.Input.Move_Down);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Type_Ahead_Buffer (Model),
         "",
         "an arrow key clears the type-ahead buffer");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Selected_Index (Model), 4, "arrow key moves selection to date");
      Feed ("d");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Selected_Index (Model),
         1,
         "a keystroke after the reset starts a fresh single-letter cycle (delta)");

      --  Reset trigger (focus change): focusing a text field clears the buffer,
      --  and returning to the grid begins a fresh prefix.
      Model := New_Grid_Model;
      Feed ("d");
      Feed ("u");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Selected_Index (Model),
         3,
         "du selects dune before the focus change");
      Files.Model.Focus_Path_Input (Model);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Type_Ahead_Buffer (Model),
         "",
         "focusing a text field clears the type-ahead buffer");

      --  Typing into the focused text field edits the field and never moves the
      --  grid selection (the path input, unlike the filter, does not reproject).
      declare
         Before        : constant Natural := Files.Model.Selection.Selected_Index (Model);
         Before_Length : constant Natural := Files.Model.Path_Input_Text (Model)'Length;
      begin
         Feed ("x");
         Files_Suite.Support.Assert_Equal
           (Files.Model.Path_Input_Text (Model)'Length,
            Before_Length + 1,
            "typed text lands in the focused path input");
         Files_Suite.Support.Assert_Equal
           (Files.Model.Selection.Type_Ahead_Buffer (Model),
            "",
            "typing into a text field never feeds type-ahead");
         Files_Suite.Support.Assert_Equal
           (Files.Model.Selection.Selected_Index (Model),
            Before,
            "typing into a text field does not jump the grid selection");
      end;

      --  Back on the grid, a fresh keystroke starts a new prefix.
      Files.Model.Cancel_Focus_Or_Edit (Model);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Focus (Model),
         Files.UI_Types.Focus_None,
         "cancelling returns focus to the grid");
      Feed ("d");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Type_Ahead_Buffer (Model),
         "d",
         "a keystroke after the focus reset starts a fresh prefix");
   end Test_Type_Ahead_Selection;
