with Files.Model.Clipboard;
with Files.Model.Field_Selection;
with Files_Suite.Listings;
with Files.Controller.Testing;
with Files.Input_Actions;
with Files.Interaction;
with Files.Model.Command_Palette;
with Files.Model.Settings_Pane;
with Files.Overlays;
with Files_Suite.Support.Disk;
with Guikit.Draw;
with Guikit.Layout;
with Guikit.Settings_Panel;
separate (Files_Suite.Commands)
   --  A rename field's text can be selected: all of it by Ctrl+A, part of it
   --  by the pointer dragged over it. What is typed replaces the selection, a
   --  delete takes it out, and a caret that moves leaves nothing selected.
   procedure Test_Rename_Text_Selection (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Load     : Files.File_System.Directory_Load_Result;
      Model    : Files.Model.Window_Model;
      Result   : Files.Controller.Controller_Result;
      Ctrl     : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers;
      Caret    : Natural := 0;
      Other    : Natural := 0;

      procedure Note (Item_Index : Natural; Value : Files.Types.UString; Cursor : Natural; Anchor : Natural) is
         pragma Unreferenced (Item_Index, Value);
      begin
         Caret := Cursor;
         Other := Anchor;
      end Note;

      procedure Read is
      begin
         Files.Model.Rename.For_Each_Field (Model, Note'Access);
      end Read;

      procedure Start is
      begin
         Reset_Root;
         Write_File (Join (Root, "old.txt"));
         Load := Files_Suite.Listings.Load_Directory (Root, Settings);
         Files.Model.Initialize (Model, Root, Load.Items, Root);
         Select_Name (Model, "old.txt");
         Files_Suite.Support.Discard (Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_F2));
      end Start;
   begin
      Ctrl (Guikit.Input.Control_Key) := True;

      Start;
      Read;
      Assert (Other = Caret, "a rename begins with nothing selected");
      Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_A, Ctrl);
      Files_Suite.Support.Assert_Equal
        (Result.Status, Files.Controller.Controller_Text_Updated, "Ctrl+A in a rename field is the field's");
      Read;
      Assert (Other = 0 and then Caret = 7, "Ctrl+A selects the whole name:" & Other'Image & Caret'Image);
      Assert (Files.Model.Rename.Is_Active (Model), "Ctrl+A leaves the rename open");
      --  Ctrl+Shift+A (Deselect All) ends it: the name and the caret stay.
      declare
         Both : Guikit.Input.Modifier_Set := Ctrl;
      begin
         Both (Guikit.Input.Shift_Key) := True;
         Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_A, Both);
         Files_Suite.Support.Assert_Equal
           (Result.Status, Files.Controller.Controller_Text_Updated, "Ctrl+Shift+A in a rename field is the field's");
         Read;
         Assert (Other = Caret and then Caret = 7, "nothing is selected, the caret where it was:" & Caret'Image);
         Assert (Files.Model.Rename.Is_Active (Model) and then Files.Model.Rename.Selected_Text (Model) = "",
                 "and the rename stays open");
         Files_Suite.Support.Discard (Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_A, Ctrl));
      end;
      Files_Suite.Support.Discard (Files.Controller.Append_Focused_Text (Model, "new"));
      Files_Suite.Support.Assert_Equal (Files.Model.Rename.Text (Model), "new", "typing replaces the selected name");
      Read;
      Assert (Other = Caret and then Caret = 3, "what was typed is not selected");

      --  The pointer dragged from a press at 1 to 5, then back to 0.
      Start;
      Files_Suite.Support.Discard
        (Files.Controller.Handle_Text_Click (Model, Files.UI_Types.Focus_Rename_Input, 1, Item_Index => 1));
      Read;
      Assert (Other = Caret and then Caret = 1, "a press puts the caret and selects nothing");
      Files_Suite.Support.Discard
        (Files.Controller.Handle_Text_Click
           (Model, Files.UI_Types.Focus_Rename_Input, 5, Item_Index => 1, Extend => True));
      Read;
      Assert (Other = 1 and then Caret = 5, "a drag selects from the press to the pointer");
      Files_Suite.Support.Discard
        (Files.Controller.Handle_Text_Click
           (Model, Files.UI_Types.Focus_Rename_Input, 0, Item_Index => 1, Extend => True));
      Read;
      Assert (Other = 1 and then Caret = 0, "a drag back past the press keeps where it began");
      Files_Suite.Support.Discard
        (Files.Controller.Handle_Text_Click
           (Model, Files.UI_Types.Focus_Rename_Input, 5, Item_Index => 1, Extend => True));
      Files_Suite.Support.Discard
        (Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Backspace));
      Files_Suite.Support.Assert_Equal
        (Files.Model.Rename.Text (Model), "oxt", "Backspace takes the selected text out, and no more");
      Read;
      Assert (Other = Caret and then Caret = 1, "the caret is where the selection began");

      --  A caret that moves leaves nothing selected, and nothing is lost.
      Start;
      Files_Suite.Support.Discard (Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_A, Ctrl));
      Files_Suite.Support.Discard (Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Home));
      Read;
      Assert (Other = Caret and then Caret = 0, "Home ends the selection at the name's start");
      Files_Suite.Support.Discard (Files.Controller.Append_Focused_Text (Model, "x"));
      Files_Suite.Support.Assert_Equal (Files.Model.Rename.Text (Model), "xold.txt", "the name is whole after it");

      --  Shift with a caret key selects from where the caret stood.
      Start;
      declare
         Shift      : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers;
         Ctrl_Shift : Guikit.Input.Modifier_Set := Ctrl;
      begin
         Shift (Guikit.Input.Shift_Key) := True;
         Ctrl_Shift (Guikit.Input.Shift_Key) := True;
         --  F2 puts the caret before the extension, at 3.
         Files_Suite.Support.Discard
           (Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Left, Shift));
         Read;
         Assert (Other = 3 and then Caret = 2, "Shift+Left selects one character back:" & Other'Image & Caret'Image);
         Files_Suite.Support.Discard
           (Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Home, Shift));
         Read;
         Assert (Other = 3 and then Caret = 0, "Shift+Home selects to the name's start");
         Files_Suite.Support.Assert_Equal
           (Files.Model.Rename.Selected_Text (Model), "old", "the selected text is what lies between");
         Files_Suite.Support.Discard
           (Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_End, Shift));
         Read;
         Assert (Other = 3 and then Caret = 7, "Shift+End selects to the name's end, from where it began");
         Files_Suite.Support.Discard
           (Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Left, Ctrl_Shift));
         Read;
         Assert (Other = 3 and then Caret < 7, "Ctrl+Shift+Left takes a word off the selection:" & Caret'Image);
         Files_Suite.Support.Discard (Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Left));
         Read;
         Assert (Other = Caret, "a plain arrow ends the selection");
      end;

      --  Ctrl+C copies the selected text, Ctrl+X cuts it: the name's text,
      --  not the folder's items.
      Start;
      Files_Suite.Support.Discard
        (Files.Controller.Handle_Text_Click (Model, Files.UI_Types.Focus_Rename_Input, 0, Item_Index => 1));
      Files_Suite.Support.Discard
        (Files.Controller.Handle_Text_Click
           (Model, Files.UI_Types.Focus_Rename_Input, 3, Item_Index => 1, Extend => True));
      Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_C, Ctrl);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Clipboard.System_Request_Text (Model), "old", "Ctrl+C asks for the selected text to be copied");
      Files_Suite.Support.Assert_Equal (Files.Model.Rename.Text (Model), "old.txt", "copying changes nothing");
      Assert (not Files.Model.Clipboard.Has_Items (Model), "no file is put on the clipboard");
      Files.Model.Clipboard.Clear_System_Request (Model);
      Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_X, Ctrl);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Clipboard.System_Request_Text (Model), "old", "Ctrl+X asks for the selected text to be copied");
      Files_Suite.Support.Assert_Equal (Files.Model.Rename.Text (Model), ".txt", "and takes it out of the name");
      Assert (Files.Model.Rename.Is_Active (Model), "the rename stays open");

      --  A double click selects the word under it.
      Start;
      Files_Suite.Support.Discard
        (Files.Controller.Handle_Text_Click
           (Model, Files.UI_Types.Focus_Rename_Input, 1, Item_Index => 1, Word => True));
      Files_Suite.Support.Assert_Equal
        (Files.Model.Rename.Selected_Text (Model), "old", "a double click in a word selects that word");
      Files_Suite.Support.Discard
        (Files.Controller.Handle_Text_Click
           (Model, Files.UI_Types.Focus_Rename_Input, 5, Item_Index => 1, Word => True));
      Files_Suite.Support.Assert_Equal
        (Files.Model.Rename.Selected_Text (Model), "txt", "and in the extension, the extension");

      --  The path field's text is selected, copied, cut and pasted over in
      --  the same way, and the filter's.
      declare
         Shift : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers;

         procedure Press (Key : Guikit.Input.Key_Code; Held : Guikit.Input.Modifier_Set) is
         begin
            Result := Files.Controller.Testing.Handle_Key (Model, Settings, Key, Held);
         end Press;

         procedure Click (Position : Natural; Extend, Word : Boolean := False) is
         begin
            Files_Suite.Support.Discard
              (Files.Controller.Handle_Text_Click
                 (Model, Files.UI_Types.Focus_Path_Input, Position, Extend => Extend, Word => Word));
         end Click;

         procedure Selected (Expected, Message : String) is
         begin
            Files_Suite.Support.Assert_Equal (Files.Model.Field_Selection.Selected_Text (Model), Expected, Message);
         end Selected;

         procedure Holds (Expected, Message : String) is
         begin
            Files_Suite.Support.Assert_Equal (Files.Model.Focused_Text (Model), Expected, Message);
         end Holds;
      begin
         Shift (Guikit.Input.Shift_Key) := True;
         Start;
         Press (Guikit.Input.Key_Escape, Guikit.Input.No_Modifiers);
         Click (2, Extend => True);
         Selected ("", "a click that focuses the path selects nothing, Shift or not");
         Files.Model.Set_Path_Input_Text (Model, "/usr/share/doc");
         Press (Guikit.Input.Key_A, Ctrl);
         Selected ("/usr/share/doc", "Ctrl+A selects the whole path");
         Assert (Files.Model.Selection.Selected_Count (Model) = 1, "and none of the folder's items");
         Files.Model.Clipboard.Clear_System_Request (Model);
         Press (Guikit.Input.Key_C, Ctrl);
         Files_Suite.Support.Assert_Equal
           (Files.Model.Clipboard.System_Request_Text (Model), "/usr/share/doc", "Ctrl+C copies it");
         Assert (not Files.Model.Clipboard.Has_Items (Model), "and no file");
         Click (5);
         Selected ("", "a click leaves nothing selected");
         Click (10, Extend => True);
         Selected ("share", "a drag, or a click with Shift, selects up to the pointer");
         Press (Guikit.Input.Key_X, Ctrl);
         Holds ("/usr//doc", "Ctrl+X takes it out");
         Press (Guikit.Input.Key_V, Ctrl);
         Files_Suite.Support.Assert_Equal
           (Result.Status, Files.Controller.Controller_Needs_Clipboard_Text, "Ctrl+V asks for the clipboard's text");
         Files_Suite.Support.Discard
           (Files.Controller.Paste_Text (Model, "lo" & ASCII.HT & "cal" & ASCII.CR & ASCII.LF));
         Holds ("/usr/lo cal/doc", "which is put in on one line, its end left out");
         Click (6, Word => True);
         Selected ("lo", "a double click selects the word");
         Files_Suite.Support.Discard (Files.Controller.Append_Focused_Text (Model, "x"));
         Holds ("/usr/x cal/doc", "typing replaces what is selected");
         Press (Guikit.Input.Key_End, Shift);
         Selected (" cal/doc", "Shift+End selects to the end");
         Press (Guikit.Input.Key_Left, Shift);
         Selected (" cal/do", "Shift+Left takes a character off");
         Press (Guikit.Input.Key_Delete, Guikit.Input.No_Modifiers);
         Holds ("/usr/xc", "Delete takes the selected text out, and no more");
         Press (Guikit.Input.Key_Home, Shift);
         Selected ("/usr/x", "Shift+Home selects to the start");
         Press (Guikit.Input.Key_Home, Guikit.Input.No_Modifiers);
         Files_Suite.Support.Assert_Equal
           (Result.Status, Files.Controller.Controller_Text_Updated, "Home there ends the selection");
         Selected ("", "though the caret stays");
         Files_Suite.Support.Discard (Files.Controller.Paste_Text (Model, Character'Val (16#FF#) & "x"));
         Holds ("/usr/xc", "bytes that are no text are not pasted");

         Files.Model.Focus_Filter_Input (Model);
         Files_Suite.Support.Discard (Files.Controller.Paste_Text (Model, "old"));
         Press (Guikit.Input.Key_A, Ctrl);
         Files_Suite.Support.Discard (Files.Controller.Append_Focused_Text (Model, "n"));
         Holds ("n", "the filter's text is selected and replaced alike");

         --  An overlay's own text, where its last frame drew it.
         declare
            package IA renames Files.Input_Actions;
            use type IA.Input_Action_Kind;
            Region : constant Files.Overlays.Overlay_Region :=
              (X => 0, Y => 0, Width => 700, Height => 500, Clip_Width => 700, Clip_Height => 500, Line_Height => 20);
            Rects  : Guikit.Draw.Rectangle_Command_Vectors.Vector;
            Text   : Guikit.Draw.Text_Command_Vectors.Vector;
            Icons  : Guikit.Draw.Icon_Command_Vectors.Vector;
            Nodes  : Guikit.Draw.Accessibility_Node_Vectors.Vector;
            Cell   : constant Positive := Guikit.Layout.Caret_Advance_Width (20);
            X, Y   : Natural := 0;

            --  The place of the text drawn as Shown.
            procedure Find (Shown : String) is
            begin
               X := 0;
               for Command of Text loop
                  if Ada.Strings.Unbounded.To_String (Command.Text) = Shown then
                     X := Command.X;
                     Y := Command.Y + 4;
                  end if;
               end loop;
               Assert (X > 0, "drawn: " & Shown);
            end Find;

            --  A press at Column of the text, on the overlay of Kind.
            function At_Column (Kind : IA.Input_Action_Kind; Column : Natural) return IA.Input_Action is
              (Files.Interaction.Overlay_Text_Click
                 (Model,
                  (if Kind = IA.Settings_Click_Input_Action
                   then (Kind => IA.Settings_Click_Input_Action, Click_X => X + Column * Cell, Click_Y => Y)
                   else (Kind => IA.Command_Result_Click_Input_Action, Click_X => X + Column * Cell, Click_Y => Y))));

            procedure Act (Action : IA.Input_Action; Word : Boolean := False) is
            begin
               Files_Suite.Support.Discard
                 (Files.Controller.Handle_Text_Click
                    (Model, Action.Focus_Target, Action.Cursor_Position, Extend => Action.Extend_Selection,
                     Word => Word));
            end Act;
         begin
            Files.Model.Command_Palette.Open (Model);
            Files_Suite.Support.Discard (Files.Controller.Append_Focused_Text (Model, "one two"));
            Files.Overlays.Build_Palette_Frame
              (Model => Model, Region => Region, Focused => True,
               Rectangles => Rects, Text => Text, Icons => Icons, Accessibility => Nodes);
            Find ("one two");
            Act (At_Column (IA.Command_Result_Click_Input_Action, 4));
            Act (Files.Interaction.Overlay_Text_Drag (Model, X + 90 * Cell));
            Selected ("two", "the palette's query is selected by dragging");
            Press (Guikit.Input.Key_X, Ctrl);
            Holds ("one ", "and cut");
            Press (Guikit.Input.Key_Home, Shift);
            Selected ("one ", "Shift+Home selects in it");
            Act (At_Column (IA.Command_Result_Click_Input_Action, 1), Word => True);
            Files_Suite.Support.Discard (Files.Controller.Append_Focused_Text (Model, "x"));
            Holds ("x ", "a word chosen there is typed over");
            Y := 499;
            Assert (At_Column (IA.Command_Result_Click_Input_Action, 0).Kind = IA.Command_Result_Click_Input_Action,
                    "a press beside the query stays the palette's");
            Files.Model.Command_Palette.Close (Model);

            declare
               Changed : Files.Settings.Settings_Model := Settings;
               Done    : Files.Interaction.Interaction_Result;

               procedure Key (Code : Guikit.Input.Key_Code; Held : Guikit.Input.Modifier_Set) is
               begin
                  Files.Interaction.Handle_Key
                    (Model, Changed, Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "text.conf"),
                     Code, Held, Result => Done);
               end Key;
            begin
               Key (Guikit.Input.Key_Comma, Ctrl);
               --  The first text of the sections in turn.
               for Step in 1 .. 200 loop
                  exit when Files.Model.Settings_Pane.Focused_Kind (Model) in Guikit.Settings_Panel.Text;
                  Key (Guikit.Input.Key_Tab, (if Step mod 25 = 0 then Ctrl else Guikit.Input.No_Modifiers));
               end loop;
               Assert (Files.Model.Settings_Pane.Focused_Kind (Model) in Guikit.Settings_Panel.Text,
                       "the settings have a text field");
            end;
            Press (Guikit.Input.Key_A, Ctrl);
            Files_Suite.Support.Discard (Files.Controller.Append_Focused_Text (Model, "abc def"));
            Holds ("abc def", "Ctrl+A and typing replace a setting's text");
            Rects.Clear;
            Text.Clear;
            Nodes.Clear;
            Files.Overlays.Build_Settings_Frame
              (Model => Model, Region => Region, Focused => True,
               Rectangles => Rects, Text => Text, Accessibility => Nodes);
            Find ("abc def");
            Act (At_Column (IA.Settings_Click_Input_Action, 0));
            Act (Files.Interaction.Overlay_Text_Drag (Model, X + 3 * Cell));
            Selected ("abc", "a setting's text is selected by dragging");
            Files.Model.Clipboard.Clear_System_Request (Model);
            Press (Guikit.Input.Key_C, Ctrl);
            Files_Suite.Support.Assert_Equal
              (Files.Model.Clipboard.System_Request_Text (Model), "abc", "and copied");
         end;
      end;
   end Test_Rename_Text_Selection;
