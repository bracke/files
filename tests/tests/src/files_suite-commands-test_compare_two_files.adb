with Ada.Strings.Fixed;
with Files.Commands.Context_Menus;
with Files.Commands.Status;
with Files.Diff_Frames;
with Files.Localization;
with Files.Rendering.Layouts;
with Files.Search_Bar;
with Guikit.Draw;
with Guikit.Input;
with Files.Diffing.Testing;
with Files.Item_Lists;
with Guikit.Diff_View;
with Guikit.Layout;
with Guikit.Text_Fields;
with Hostkit.Fs;
with Hostkit.Metadata;
separate (Files_Suite.Commands)
   procedure Test_Compare_Two_Files (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Files.Diffing;
      use type Files.Commands.Command_Id;
      use type Guikit.Diff_View.Row_Kind;
      LF       : constant Character := ASCII.LF;
      Left     : constant String := Join (Root, "left.txt");
      Right    : constant String := Join (Root, "right.txt");
      Old_Text : constant String := "one" & LF & "two" & LF & "three" & LF & "four" & LF;
      New_Text : constant String := "one" & LF & "2" & LF & "three" & LF & "four" & LF & "five";

      function Offers_Compare (Two_Files : Boolean) return Boolean is
         Rows : constant Files.Commands.Context_Menus.Context_Menu_Rows :=
           Files.Commands.Context_Menus.Context_Menu_Rows_For
             (Files.UI_Types.Context_Menu_Item, Listed_Elsewhere => False, Two_Files => Two_Files);
      begin
         return (for some Row in 1 .. Rows.Count =>
                   Rows.Rows (Row).Command = Files.Commands.Compare_Selected_Files_Command);
      end Offers_Compare;
   begin
      Reset_Root;
      --  Written byte for byte: the helper's text files end in a line end.
      Assert (Save (Left, Old_Text) and then Save (Right, New_Text), "a file is written");
      Ada.Directories.Create_Path (Join (Root, "folder"));

      --  The command: for two selected files, and only then in the menu.
      declare
         Items : Files.Items.Item_Vectors.Vector;
         Model : Files.Model.Window_Model;
      begin
         Items.Append (Files.Item_Lists.Make_Item (Root, "folder", Files.Types.Directory_Item, "inode/directory"));
         Items.Append (Files.Item_Lists.Make_Item (Root, "left.txt", Files.Types.Regular_File_Item, "text/plain"));
         Items.Append (Files.Item_Lists.Make_Item (Root, "right.txt", Files.Types.Regular_File_Item, "text/plain"));
         Files.Model.Initialize (Model, Root, Items, Root);
         Select_Name (Model, "left.txt");
         Assert
           (not Files.Commands.Status.Is_Enabled (Files.Commands.Compare_Selected_Files_Command, Model),
            "one file is nothing to compare");
         Files.Model.Selection.Select_All_Visible (Model);
         Assert
           (not Files.Model.Selection.Two_Files_Selected (Model)
            and then not Files.Commands.Status.Is_Enabled (Files.Commands.Compare_Selected_Files_Command, Model),
            "nor are three items");
         Files.Model.Selection.Select_Visible_Range (Model, 1, 2);
         Assert
           (not Files.Commands.Status.Is_Enabled (Files.Commands.Compare_Selected_Files_Command, Model),
            "nor a folder and a file");
         Files.Model.Selection.Select_Visible_Range (Model, 2, 3);
         Assert
           (Files.Model.Selection.Two_Files_Selected (Model)
            and then Files.Commands.Status.Is_Enabled (Files.Commands.Compare_Selected_Files_Command, Model),
            "two files are compared");
      end;
      Assert (Offers_Compare (True) and then not Offers_Compare (False),
              "the item menu offers Compare for two files and not otherwise");

      --  The comparison: changes found, copied either way, taken back.
      declare
         Doc : Document;
      begin
         --  Whitespace is ignored unless asked for: lines that differ only
         --  in it are no change, and the texts are still not the same.
         Set_Texts (Doc, "a b" & LF & "  c" & LF, "a  b" & LF & "c " & LF);
         Assert (Doc.Ignore_Whitespace and then Doc.Changes.Is_Empty, "whitespace alone is no change by default");
         Assert (not Same_Text (Doc), "though the texts differ");
         Set_Ignore_Whitespace (Doc, False);
         Assert (not Doc.Changes.Is_Empty, "compared, it is a change");
         Set_Ignore_Whitespace (Doc, True);
         Assert (Doc.Changes.Is_Empty, "and ignored again, none");

         Set_Texts (Doc, Old_Text, New_Text);
         Assert (Natural (Doc.Changes.Length) = 2, "a changed line and an added one:" & Doc.Changes.Length'Image);
         Assert (Doc.Rows (2).Kind = Guikit.Diff_View.Changed and then Doc.Rows (5).Kind = Guikit.Diff_View.Right_Only,
                 "aligned into rows");
         Assert (Line (Doc, Left_Side, 2) = "two" & LF and then Line (Doc, Right_Side, 9) = "", "lines by number");
         Assert (Neighbour (Doc, 1, Forward => True) = 2 and then Neighbour (Doc, 2, Forward => True) = 2
                 and then Neighbour (Doc, 2, Forward => False) = 1, "next and previous stop at the ends");

         Copy_Change (Doc, 1, To => Right_Side);
         Assert (Text_Of (Doc, Right_Side) = Old_Text & "five", "the left's line replaced the right's");
         Assert (Doc.Modified (Right_Side) and then not Doc.Modified (Left_Side), "only that side is modified");
         Assert (Natural (Doc.Changes.Length) = 1, "and the change is gone");

         Copy_Change (Doc, 1, To => Left_Side);
         Assert (Text_Of (Doc, Left_Side) = Old_Text & "five", "an added line is copied across");
         Assert (Doc.Changes.Is_Empty and then (for all Row of Doc.Rows => Row.Kind = Guikit.Diff_View.Same),
                 "the two are now the same");

         Assert (Undo (Doc) and then Text_Of (Doc, Left_Side) = Old_Text and then not Doc.Modified (Left_Side),
                 "undo takes the last copy back");
         Assert (Undo (Doc) and then Text_Of (Doc, Right_Side) = New_Text and then not Doc.Modified (Right_Side)
                 and then not Undo (Doc), "and the one before, and then nothing");

         --  A last line without its line end gains one when lines follow it.
         --  Whitespace compared: ignored, a missing line end is no difference.
         Set_Ignore_Whitespace (Doc, False);
         Set_Texts (Doc, "a" & LF & "b" & LF & "c" & LF, "a" & LF & "b");
         Copy_Change (Doc, 1, To => Left_Side);
         Assert (Text_Of (Doc, Left_Side) = "a" & LF & "b", "a removal is copied as one");
         Set_Texts (Doc, "a" & LF & "c", "a" & LF & "b" & LF & "c");
         Assert (Natural (Doc.Changes.Length) = 1, "one inserted line");
      end;

      --  Reading: text only, and within the size limit.
      declare
         Text : Unbounded_String;
      begin
         Assert (Read (Left, Text) = Read_As_Text and then To_String (Text) = Old_Text, "a text file is read whole");
         Assert (Read (Join (Root, "missing.txt"), Text) = Unreadable and then Length (Text) = 0,
                 "a missing file is unreadable");
         Assert (Read (Join (Root, "folder"), Text) = Unreadable and then Length (Text) = 0, "so is a folder");
         --  As large as it may be: no stack would hold it.
         Write_Filler_File (Join (Root, "long.txt"), 'x', Files.Diffing.Max_Bytes);
         Assert (Read (Join (Root, "long.txt"), Text) = Read_As_Text and then Length (Text) = Files.Diffing.Max_Bytes,
                 "a long text is read whole");
         Write_Filler_File (Join (Root, "long.txt"), 'x', Files.Diffing.Max_Bytes + 1);
         Assert (Read (Join (Root, "long.txt"), Text) = Too_Large and then Length (Text) = 0, "one larger is refused");
         Assert (Save (Join (Root, "binary.bin"), "a" & ASCII.NUL & "b"), "bytes are written as they are");
         Assert (Read (Join (Root, "binary.bin"), Text) = Not_Text and then Length (Text) = 0,
                 "a file holding NUL is not text");
      end;

      --  Written in place, a shorter text leaves nothing of the old one.
      declare
         Path : constant String := Join (Root, "in_place.txt");
         Text : Unbounded_String;
      begin
         Files.Diffing.Testing.Write_In_Place (Path, "a longer text" & LF);
         Files.Diffing.Testing.Write_In_Place (Path, "short" & LF);
         Assert (Read (Path, Text) = Read_As_Text and then To_String (Text) = "short" & LF,
                 "a file written in place holds the new text alone");
      end;

      --  A file saved over keeps its mode, and a link its target.
      if Hostkit.Metadata.Mode_Bits_Are_Native then
         declare
            Script    : constant String := Join (Root, "script.sh");
            Link      : constant String := Join (Root, "link.sh");
            Text      : Unbounded_String;
            Available : Boolean;
         begin
            Assert (Save (Script, "echo 1" & LF) and then Hostkit.Metadata.Set_Permissions (Script, 8#500#),
                    "a script only its owner may read and run");
            if Hostkit.Fs.Create_Link (Script, Link) then
               Assert (Save (Link, "echo 2" & LF), "saved through the link");
               Assert (Hostkit.Metadata.File_Permission_Bits (Script, Available) = 8#500# and then Available,
                       "the mode is kept");
               Assert (Hostkit.Fs.Is_Link (Link) and then Read (Script, Text) = Read_As_Text
                       and then To_String (Text) = "echo 2" & LF, "the link stays and its target is written");
            else
               Files_Suite.Support.Disk.Link_Not_Made ("Test_Compare_Two_Files");
            end if;
         end;
      end if;

      --  The window's view: its buttons, a copy by its arrow, saving, closing.
      declare
         use Files.Diff_Frames;
         use type Guikit.Draw.Render_Color;
         View   : State := Open (Left, Right);
         Layout : Frame_Layout := Layout_Of (View, 1000, 600, 20);
         Drawn  : Frame;
         Icons  : Natural;
         Loaded : Unbounded_String;

         function Wrote (Piece : String) return Boolean is
           (for some Command of Drawn.Text => To_String (Command.Text) = Piece);

         function Wrote_Red (Piece : String) return Boolean is
           (for some Command of Drawn.Text =>
              To_String (Command.Text) = Piece and then Command.Color = Guikit.Draw.Error_Text_Color);

         --  The frame drawn afresh.
         procedure Redraw (Pointer : Pointer_State := (others => <>)) is
         begin
            Drawn := (others => <>);
            Build (View, Layout, Pointer, Drawn);
         end Redraw;

         function Says (Piece : String) return Boolean is
           (for some Command of Drawn.Overlay_Text => Index (Command.Text, Piece) > 0);

         function Offers_Key
           (Key : Guikit.Input.Key_Code; Shift, Control : Boolean := False) return Boolean is
           (Search_Key
              (View, Layout, Key,
               [Guikit.Input.Shift_Key => Shift, Guikit.Input.Control_Key => Control, others => False]));

         procedure Press (Which : Button) is
         begin
            Click (View, Layout, Layout.Buttons (Which).X + 2, Layout.Buttons (Which).Y + 2);
         end Press;
      begin
         Assert (Length (View.Problem) = 0 and then View.Current_Change = 1, "opened at its first change");
         Press (Previous_Button);
         Press (Undo_Button);
         Press (Save_Button);
         Assert (View.Current_Change = 1 and then Length (View.Message) = 0,
                 "a button with nothing to do does nothing");
         Assert (Layout.View.Y > Layout.Bar_Height and then Layout.Status_Y > Layout.View.Y
                 and then Layout.Buttons (Save_Button).X > Layout.Buttons (Undo_Button).X,
                 "a bar, the names, the view, the status line");
         Redraw;
         Assert (Wrote ("left.txt") and then Wrote ("right.txt") and then Wrote ("three"),
                 "the names head the two texts");
         Icons := Natural (Drawn.Triangles.Length) - 4;
         Assert (Icons > Button_Boxes'Length, "each button has its icon, each change its two arrows");
         Assert (Layout.Bar_Height = Files.Rendering.Layouts.Toolbar_Height (20)
                 and then (for all Which in Button => Layout.Buttons (Which).Width > 0)
                 and then Layout.Search.X >= Layout.Buttons (Button'Last).X + Layout.Buttons (Button'Last).Width,
                 "the bar is as high as a window's toolbar; the search field is right of the buttons");
         declare
            At_Save : constant Box := Layout.Buttons (Save_Button);
         begin
            Assert (Drawn.Overlay_Text.Is_Empty, "no tooltip away from the buttons");
            Redraw ((X => At_Save.X + 3, Y => At_Save.Y + 3, others => <>));
            Assert (Drawn.Overlay_Text.Is_Empty, "nor before the pointer rests");
            Redraw ((X => At_Save.X + 3, Y => At_Save.Y + 3, Rested => True, others => <>));
            Assert (Says (Files.Localization.Text ("diff.save")) and then Says ("+S)"),
                    "then it says the button's name and key");
         end;

         declare
            function Lit return Boolean is
              (for some Command of Drawn.Rectangles =>
                 Command.Color = Guikit.Draw.Selection_Color and then Command.Height > 1
                 and then Command.X >= Layout.Buttons (Whitespace_Button).X
                 and then Command.X < Layout.Search.X and then Command.Y < Layout.Bar_Height);
         begin
            Redraw;
            Assert (Guikit.Draw."=" (Drawn.Rectangles.First_Element.Color, Guikit.Draw.Pane_Color)
                    and then Drawn.Rectangles.First_Element.Height = Layout.Height,
                    "the texts are on Quick Look's page");
            Assert (not Lit, "ignoring whitespace, as is usual, lights no button");
            Press (Whitespace_Button);
            Redraw;
            Assert (Lit, "counting it does");
            Press (Whitespace_Button);
         end;

         --  A side's text selected: by a press and a drag, by word, by line
         --  and from a line's number; all of it, and nothing of a gap.
         declare
            Cell : constant Positive := Guikit.Layout.Caret_Advance_Width (20);

            function X_Of (On_Right : Boolean; Column : Natural) return Natural is
              ((if On_Right then Layout.View.Right_X else Layout.View.Left_X) + Layout.View.Gutter_Width + Cell / 2
               + Column * Cell + 1);
            function Y_Of (Row : Positive) return Natural is (Layout.View.Y + (Row - 1) * 20 + 10);

            procedure Holds (Expected, Message : String) is
            begin
               Files_Suite.Support.Assert_Equal (Selected_Text (View, "|"), Expected, Message);
               Assert (Has_Selection (View) = (Expected /= ""), Message & ", or nothing");
            end Holds;
         begin
            Click (View, Layout, X_Of (False, 1), Y_Of (1));
            Holds ("", "a press selects nothing yet");
            Drag_To (View, Layout, X_Of (False, 2), Y_Of (2));
            Holds ("ne|tw", "a drag selects up to the pointer, over lines");
            Redraw;
            Assert ((for some Command of Drawn.Rectangles =>
                       Command.Color = Guikit.Draw.Syntax_Selection_Color and then Command.Width = 2 * Cell
                       and then Command.X = X_Of (False, 0) - 1), "it is marked");
            End_Drag (View);
            Drag_To (View, Layout, X_Of (False, 0), Y_Of (3));
            Holds ("ne|tw", "the button let go, the pointer selects no more");
            Click (View, Layout, X_Of (False, 5), Y_Of (3), Extend => True);
            Holds ("ne|two|three", "Shift goes on from the press");
            Click (View, Layout, X_Of (True, 1), Y_Of (3), Clicks => 2);
            Holds ("three", "a double click selects a word, of the other side");
            Click (View, Layout, Layout.View.Right_X + 1, Y_Of (1));
            Holds ("one", "a click on a number its line");
            Drag_To (View, Layout, Layout.View.Right_X + 1, Y_Of (3));
            Assert (Ada.Strings.Fixed.Count (Selected_Text (View, "|"), "|") = 2, "a drag from it whole lines");
            End_Drag (View);
            Click (View, Layout, X_Of (False, 0), Y_Of (5));
            Holds ("", "a gap has no text");
            Click (View, Layout, X_Of (False, 0), Y_Of (1));
            Select_All (View);
            Holds ("one|two|three|four", "all of the side pressed on");
            Assert (not Auto_Scroll (View, Layout, X_Of (False, 0), 5_000), "all shown, nothing scrolls");
            Clear_Selection (View);
            Holds ("", "cleared");

            --  The right-click menu: Copy and Select All, for the side it is
            --  opened on, by the pointer and by the keyboard.
            Right_Click (View, Layout, Layout.Buttons (Save_Button).X, Layout.Buttons (Save_Button).Y);
            Assert (not View.Menu_Open, "the bar has no menu");
            Right_Click (View, Layout, X_Of (True, 3), Y_Of (2));
            Redraw;
            Assert (View.Menu_Open and then Says (Files.Localization.Text ("command.selection.select_all")),
                    "a text has one");
            Assert (Menu_Key (View, Layout, Guikit.Input.Key_Down, Guikit.Input.No_Modifiers)
                    and then View.Menu_Row = 2, "nothing selected, Copy is passed over");
            Assert (Menu_Key (View, Layout, Guikit.Input.Key_Return, Guikit.Input.No_Modifiers)
                    and then not View.Menu_Open, "Enter runs the row");
            Holds ("one|2|three|four|five", "all of the side the menu was opened on");
            Right_Click (View, Layout, X_Of (False, 3), Y_Of (2));
            Click (View, Layout, X_Of (False, 3) + 10, Y_Of (2) + 12);
            Assert (View.Copy_Wanted and then not View.Menu_Open, "a click on Copy copies");
            Holds ("one|2|three|four|five", "what is selected, on whichever side");
            View.Copy_Wanted := False;
            Assert (Menu_Key (View, Layout, Guikit.Input.Key_Menu, Guikit.Input.No_Modifiers)
                    and then View.Menu_Open, "the Menu key opens it");
            Click (View, Layout, 1, 1);
            Assert (not View.Menu_Open and then not View.Copy_Wanted, "a press beside it only closes it");
            Right_Click (View, Layout, X_Of (True, 3), Y_Of (2));
            Assert (Menu_Key (View, Layout, Guikit.Input.Key_Escape, Guikit.Input.No_Modifiers)
                    and then not View.Menu_Open and then Has_Selection (View), "Escape closes the menu alone");
            Assert (not Menu_Key (View, Layout, Guikit.Input.Key_Escape, Guikit.Input.No_Modifiers),
                    "closed, it has no keys");
            Clear_Selection (View);
         end;

         --  The search: both sides, left before right, whatever the case.
         Type_Text (View, Layout, "x");
         Assert (Length (View.Search.Text) = 0 and then not Offers_Key (Guikit.Input.Key_N),
                 "until the field has the keyboard, letters are the window's");
         Click (View, Layout, Layout.Search.X + 4, Layout.Search.Y + 4);
         Assert (View.Searching and then Offers_Key (Guikit.Input.Key_N), "a press in the field gives it the keyboard");
         Type_Text (View, Layout, "THREE" & LF & "four");
         Assert (To_String (View.Search.Text) = "THREE" and then Natural (View.Matches.Length) = 2
                 and then View.Current_Match = 1 and then not View.Matches (1).On_Right
                 and then View.Matches (2).On_Right, "a search finds both sides; a paste goes in up to its line end");
         Redraw;
         Assert (Wrote ("1/2") and then not Wrote_Red ("1/2") and then not Wrote_Red ("THREE"),
                 "the match shown and how many are counted");
         Assert (Offers_Key (Guikit.Input.Key_Return) and then View.Current_Match = 2, "Enter goes to the next");
         Assert (Offers_Key (Guikit.Input.Key_F3) and then View.Current_Match = 1, "round to the first");
         Assert (Offers_Key (Guikit.Input.Key_F3, Shift => True) and then View.Current_Match = 2, "and back");
         Assert (Offers_Key (Guikit.Input.Key_Home) and then View.Search.Cursor = 0
                 and then Offers_Key (Guikit.Input.Key_Delete)
                 and then To_String (View.Search.Text) = "HREE"
                 and then Offers_Key (Guikit.Input.Key_End)
                 and then Offers_Key (Guikit.Input.Key_Backspace, Control => True)
                 and then Length (View.Search.Text) = 0 and then View.Matches.Is_Empty,
                 "the field is edited as any other");
         --  Its text is selected, copied and replaced as any field's.
         Type_Text (View, Layout, "one two");
         Redraw;
         Assert (View.Matches.Is_Empty and then Wrote_Red ("one two") and then Wrote_Red ("0/0"),
                 "a search that finds nothing is red");
         declare
            Control : constant Guikit.Input.Modifier_Set := [Guikit.Input.Control_Key => True, others => False];
            Cell    : constant Positive := Guikit.Layout.Caret_Advance_Width (20);
         begin
            Assert (Offers_Key (Guikit.Input.Key_Home) and then Offers_Key (Guikit.Input.Key_Right, Shift => True)
                    and then Guikit.Text_Fields.Selected_Text (View.Search) = "o", "Shift and an arrow select");
            Click (View, Layout, Layout.Search_X, Layout.Search.Y + 4);
            Drag_To (View, Layout, Layout.Search_X, Layout.Search.Y + 4);
            Assert (not View.Search.Selecting, "a pointer that has not moved selects nothing");
            Drag_To (View, Layout, Layout.Search_X + 3 * Cell, Layout.Search.Y + 90);
            End_Drag (View);
            Assert (Guikit.Text_Fields.Selected_Text (View.Search) = "one", "the pointer dragged selects");
            Click (View, Layout, Layout.Search_X + 5 * Cell, Layout.Search.Y + 4, Clicks => 2);
            Assert (Guikit.Text_Fields.Selected_Text (View.Search) = "two", "a double click selects the word");
            Assert (Field_Key (View, Layout, Guikit.Input.Key_C, Control)
                    and then To_String (View.Copied) = "two", "Ctrl+C takes it");
            Assert (Field_Key (View, Layout, Guikit.Input.Key_X, Control)
                    and then To_String (View.Search.Text) = "one ", "Ctrl+X takes it out");
            Assert (Field_Key (View, Layout, Guikit.Input.Key_A, Control), "Ctrl+A is the field's");
         end;
         Type_Text (View, Layout, "two");
         Assert (Natural (View.Matches.Length) = 1, "one side alone has it");
         Copy (View, Layout, 1, To => Right_Side);
         Assert (Natural (View.Matches.Length) = 2, "a copied change is searched too");
         Undo (View, Layout);
         Assert (Natural (View.Matches.Length) = 1, "and so is one taken back");

         --  A regular expression, and the helper that puts one together.
         declare
            Switch : Box renames Layout.Patterns (Files.Search_Bar.Pattern_Switch);
            Helper : Box renames Layout.Patterns (Files.Search_Bar.Pattern_Helper);

            procedure Key (Which : Guikit.Input.Key_Code; Control : Boolean := False) is
            begin
               Assert (Helper_Key (View, Layout, Which, [Guikit.Input.Control_Key => Control, others => False]),
                       "every key is the open helper's");
            end Key;
         begin
            Assert (Switch.X >= Layout.Search.X + Layout.Search.Width and then Helper.X >= Switch.X + Switch.Width
                    and then Helper.X + Helper.Width <= Layout.Width, "the buttons stand beside the field");
            Assert (not Helper_Key (View, Layout, Guikit.Input.Key_A, Guikit.Input.No_Modifiers),
                    "closed, the helper has no keys");
            View.Search := (Text => To_Unbounded_String ("^t.+e$"), Cursor => 6, others => <>);
            Click (View, Layout, Switch.X + 2, Switch.Y + 2);
            Assert (View.Pattern and then View.Searching and then Natural (View.Matches.Length) = 2
                    and then View.Matches.First_Element.First = 0, "an expression matches whole lines on both sides");
            Redraw;
            Assert (Wrote ("1/2"), "and its matches are counted");
            Click (View, Layout, Helper.X + 2, Helper.Y + 2);
            Assert (To_String (View.Helper.Draft.Expression) = "^t.+e$", "the helper starts from the expression");
            Key (Guikit.Input.Key_Escape);
            Click (View, Layout, Switch.X + 2, Switch.Y + 2);
            Click (View, Layout, Helper.X + 2, Helper.Y + 2);
            Layout := Layout_Of (View, Layout.Width, Layout.Height, 20);
            Redraw;
            Assert (View.Helper.Open and then Layout.Helper.Width > 0
                    and then Says (Files.Localization.Text ("regexp.title")), "the helper is drawn over the texts");
            Key (Guikit.Input.Key_A, Control => True);
            Type_Text (View, Layout, "thr");
            Assert (To_String (View.Helper.Draft.Expression) = "thr" and then To_String (View.Search.Text) = "^t.+e$",
                    "typed text goes into the helper");
            Key (Guikit.Input.Key_Home);
            Key (Guikit.Input.Key_Delete);
            Key (Guikit.Input.Key_A, Control => True);
            Key (Guikit.Input.Key_C, Control => True);
            Assert (To_String (View.Copied) = "hr", "its field is edited and copied from as any other");
            Turn_Wheel (View, Layout, 1);
            Right_Click (View, Layout, Layout.View.Left_X + 60, Layout.View.Y + 2);
            Assert (View.Scroll = 0 and then not View.Menu_Open, "nothing under it takes the wheel or a right click");
            Key (Guikit.Input.Key_Return);
            Assert (not View.Helper.Open and then View.Pattern and then To_String (View.Search.Text) = "hr"
                    and then Natural (View.Matches.Length) = 2, "Enter takes the expression over");
            Click (View, Layout, Helper.X + 2, Helper.Y + 2);
            Key (Guikit.Input.Key_Escape);
            Assert (not View.Helper.Open and then To_String (View.Search.Text) = "hr", "Escape leaves the search be");
            Layout := Layout_Of (View, Layout.Width, Layout.Height, 20);
            Click (View, Layout, Switch.X + 2, Switch.Y + 2);
            Assert (not View.Pattern, "and the switch turns it off");
         end;
         Click (View, Layout, Layout.View.Left_X + 60, Layout.View.Y + 2);
         Assert (not View.Searching and then not View.Matches.Is_Empty, "a press in a text leaves the matches marked");
         Assert (Offers_Key (Guikit.Input.Key_Escape) and then View.Matches.Is_Empty
                 and then Length (View.Search.Text) = 0, "Escape ends the search");
         Assert (not Offers_Key (Guikit.Input.Key_Escape), "the next one is the window's");
         View := Open (Left, Right);
         Assert (Title (View) /= "", "the window is titled");

         Press (Next_Button);
         Press (Next_Button);
         Assert (View.Current_Change = 2, "next goes to the last change, and no further");
         Press (Previous_Button);
         Assert (View.Current_Change = 1, "previous goes back");

         --  The first arrow of the first change, on row 2: copy to the right.
         Click (View, Layout, Layout.View.Middle_X + 2, Layout.View.Y + 20 + 2);
         Assert (View.Doc.Modified (Right_Side) and then Natural (View.Doc.Changes.Length) = 1
                 and then View.Current_Change = 1, "an arrow copies its change; the next one is current");
         Redraw;
         Assert (Wrote ("right.txt *"), "a modified side is marked");
         Assert (not Close_Requested (View) and then Length (View.Message) > 0,
                 "closing with unsaved changes warns first");
         Press (Undo_Button);
         Assert (not View.Doc.Modified (Right_Side) and then Length (View.Message) = 0,
                 "undo takes the copy back");
         Assert (Close_Requested (View), "with nothing unsaved the window closes");

         Copy (View, Layout, 2, To => Left_Side);
         Press (Save_Button);
         Assert (not View.Doc.Modified (Left_Side) and then not View.Message_Failed
                 and then Length (View.Message) > 0, "a modified side is saved, and said to be");
         Assert (Read (Left, Loaded) = Read_As_Text and then To_String (Loaded) = Old_Text & "five",
                 "the file holds the merged text");
         Assert (Read (Right, Loaded) = Read_As_Text and then To_String (Loaded) = New_Text,
                 "the other file is untouched");
         Assert (not Ada.Directories.Exists (Left & ".files-diff-tmp"), "no temporary file is left");

         --  Another program writes a file meanwhile: its change is not lost
         --  to a save that did not say so.
         Copy (View, Layout, 1, To => Left_Side);
         Assert (Save (Left, "from elsewhere" & LF), "another program writes the file");
         Press (Save_Button);
         Assert (View.Doc.Modified (Left_Side) and then View.Message_Failed
                 and then Read (Left, Loaded) = Read_As_Text and then To_String (Loaded) = "from elsewhere" & LF,
                 "a file changed since it was read is said to be, not written over");
         Press (Save_Button);
         Assert (not View.Doc.Modified (Left_Side) and then not View.Message_Failed
                 and then Read (Left, Loaded) = Read_As_Text
                 and then To_String (Loaded) = Text_Of (View.Doc, Left_Side), "saving again writes over it");

         --  Both files changed meanwhile: each is said before it is lost.
         Assert (Save (Left, Old_Text) and then Save (Right, New_Text), "two files that differ");
         View := Open (Left, Right);
         Copy (View, Layout, 1, To => Left_Side);
         Copy (View, Layout, 1, To => Right_Side);
         Assert (View.Doc.Modified (Left_Side) and then View.Doc.Modified (Right_Side), "both sides are modified");
         Assert (Save (Left, "left elsewhere" & LF) and then Save (Right, "right elsewhere" & LF),
                 "another program writes both");
         Press (Save_Button);
         Assert (Ada.Strings.Unbounded.Index (View.Message, "left.txt") > 0, "the first is named");
         Press (Save_Button);
         Assert (not View.Doc.Modified (Left_Side) and then View.Doc.Modified (Right_Side)
                 and then View.Message_Failed and then Ada.Strings.Unbounded.Index (View.Message, "right.txt") > 0
                 and then Read (Right, Loaded) = Read_As_Text and then To_String (Loaded) = "right elsewhere" & LF,
                 "saving again writes over that one alone, and names the other");
         Press (Save_Button);
         Assert (not View.Doc.Modified (Right_Side) and then not View.Message_Failed, "then the other is saved too");

         Assert (Save (Left, Old_Text & "five") and then Save (Right, New_Text), "as they were");
         View := Open (Left, Right);

         Copy (View, Layout, 1, To => Left_Side);
         Assert (not Close_Requested (View) and then Close_Requested (View),
                 "asked twice, unsaved changes are discarded");

         Scroll_By (View, Layout, 5);
         Assert (View.Scroll = 0, "a text shorter than the view does not scroll");
         Layout := Layout_Of (View, 1000, 120, 20);
         Scroll_By (View, Layout, 50);
         Assert (View.Scroll = Guikit.Diff_View.Max_Scroll (Natural (View.Doc.Rows.Length), Layout.View)
                 and then View.Scroll > 0, "scrolling stops at the last row");

         --  The scrollbar: its thumb is dragged, a press beside it pages.
         Click (View, Layout, Layout.View.Bar_X + 2, Layout.View.Y + 2);
         Assert (not View.Dragging, "a thumb as long as its bar is not taken hold of");
         Layout := Layout_Of (View, 1000, 160, 20);
         Scroll_By (View, Layout, 50);
         declare
            Bar_X    : constant Integer := Layout.View.Bar_X + 2;
            Furthest : constant Natural := View.Scroll;
            Thumb    : constant Guikit.Layout.Scrollbar_Thumb :=
              Guikit.Diff_View.Thumb_Of (Natural (View.Doc.Rows.Length), Layout.View, Furthest, 20);
            Grip     : constant Integer := Layout.View.Y + Thumb.Offset + 1;
         begin
            Drag_To (View, Layout, 0, 0);
            Assert (View.Scroll = Furthest, "a pointer that holds nothing scrolls nothing");
            Click (View, Layout, Bar_X, Grip);
            Assert (View.Dragging and then View.Scroll = Furthest, "a press takes hold of the thumb, moving nothing");
            Drag_To (View, Layout, 0, Grip);
            Assert (View.Scroll = Furthest, "held still it stays");
            Drag_To (View, Layout, 0, -50);
            Assert (View.Scroll = 0, "dragged up past the bar's end it shows the first row");
            Drag_To (View, Layout, 0, 5_000);
            Assert (View.Scroll = Furthest, "and down the last");
            End_Drag (View);
            Drag_To (View, Layout, 0, 0);
            Assert (View.Scroll = Furthest, "let go, it stays");
            Click (View, Layout, Bar_X, Layout.View.Y);
            Assert (not View.Dragging and then View.Scroll < Furthest, "a press above the thumb goes a page up");
         end;

         View := Open (Left, Join (Root, "binary.bin"));
         Assert (Length (View.Problem) > 0, "a file that is not text is said, not compared");
         Layout := Layout_Of (View, 1000, 600, 20);
         Redraw;
         Assert (Natural (Drawn.Triangles.Length) = Icons and then Layout.Search.Width = 0
                 and then Wrote (To_String (View.Problem)), "in place of the texts");
      end;
   end Test_Compare_Two_Files;
