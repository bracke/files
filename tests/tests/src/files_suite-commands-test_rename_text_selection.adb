with Files.Model.Clipboard;
with Files_Suite.Listings;
with Files.Controller.Testing;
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
   end Test_Rename_Text_Selection;
