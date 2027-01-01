with Files.Commands.Status;
with Files.Controller.Clipboard_Text;
with Files.Events;
with Files.Input_Actions;
with Files.Interaction;
with Files.Model.Clipboard;
with Files.Model.Context_Menu;
with Files.Model.Quick_Look;
with Files.Quick_Look;
with Files.Rendering.Layouts.Dialogs;
with Files.Rendering.Testing;
with Files.UI_Types;
with Guikit.Draw;
with Guikit.Layout;

separate (Files_Suite.Model)
   --  A text preview's text selected by a press and a drag, by word and by
   --  line, all of it by Ctrl+A or the context menu, copied, and cleared.
   procedure Test_Quick_Look_Selection (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      package QL renames Files.Model.Quick_Look;
      use type Files.Input_Actions.Input_Action_Kind;
      use type Files.Input_Actions.Right_Click_Target;
      use type Files.UI_Types.Context_Menu_Target;
      use type Files.UI_Types.Focus_Target;
      use type Guikit.Draw.Render_Color;

      LH       : constant Positive := 20;
      Cell     : constant Positive := Guikit.Layout.Caret_Advance_Width (LH);
      Width    : constant Natural := 900;
      Height   : constant Natural := 300;
      Break    : constant String := Files.Controller.Clipboard_Text.Line_Break;
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Source   : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
      Own      : Files.Model.Window_Model;
      Result   : Files.Interaction.Interaction_Result;

      Control : constant Guikit.Input.Modifier_Set := [Guikit.Input.Control_Key => True, others => False];
      Shift   : constant Guikit.Input.Modifier_Set := [Guikit.Input.Shift_Key => True, others => False];

      function Text_Of (Name : String) return Files.Quick_Look.Quick_Look_Content is
      begin
         return Content : Files.Quick_Look.Quick_Look_Content do
            Content.Kind := Files.Quick_Look.Text_Content;
            Content.Name := To_Unbounded_String (Name);
            Content.Text_Lines.Append (To_Unbounded_String ("one two_3 four"));
            Content.Text_Lines.Append (Null_Unbounded_String);
            Content.Text_Lines.Append (To_Unbounded_String ("last line"));
         end return;
      end Text_Of;

      procedure Press (Key : Guikit.Input.Key_Code; Held : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers) is
      begin
         Files.Interaction.Handle_Key (Own, Settings, "", Key, Held, Result);
      end Press;

      --  The click's action at a cell of a row of the text.
      function Action_At (Column, Row : Natural) return Files.Input_Actions.Input_Action is
         Snap  : constant Files.Rendering.View_Snapshot := Files.Rendering.Testing.Build_Snapshot (Own);
         Panel : constant Files.Rendering.Layouts.Dialogs.Quick_Look_Layout :=
           Files.Rendering.Layouts.Dialogs.Calculate_Quick_Look_Layout
             (Files.Rendering.Layouts.Calculate_Layout (Snap, Width, Height, LH), LH,
              Whole => Snap.Preview_Window, Sound => False);
      begin
         return Files.Events.Translate_Click
           (Snapshot => Snap, Frame => Files.Rendering.Build_Frame_Commands (Snap, Width, Height, LH),
            X => Files.Rendering.Layouts.Dialogs.Preview_Text_Area (Snap.Quick_Look, Panel, LH).X + Column * Cell + 1,
            Y => Panel.Content_Y + Row * LH + LH / 2,
            Width => Width, Height => Height, Line_Height => LH);
      end Action_At;

      procedure Click
        (Column, Row : Natural;
         Unit        : Files.Quick_Look.Selection_Unit := Files.Quick_Look.By_Character;
         Extend      : Boolean := False;
         Held        : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers)
      is
         Action : Files.Input_Actions.Input_Action := Action_At (Column, Row);
      begin
         Assert (Action.Kind = Files.Input_Actions.Preview_Text_Input_Action, "a press on the text is the text's");
         Action.Unit := Unit;
         Action.Extend_To_Spot := Extend;
         Files.Interaction.Apply_Input_Action (Own, Settings, "", Action, Held, Result);
      end Click;

      procedure Right_Click is
         Action : constant Files.Input_Actions.Input_Action :=
           Files.Events.Translate_Right_Click
             (Files.Rendering.Testing.Build_Snapshot (Own), 100, 150, Width, Height, LH);
      begin
         Assert (Action.Clicked_On = Files.Input_Actions.On_Preview_Text, "a right click on the text is the text's");
         Files.Interaction.Apply_Input_Action (Own, Settings, "", Action, Guikit.Input.No_Modifiers, Result);
      end Right_Click;

      procedure Choose (Command : Files.Commands.Command_Id) is
      begin
         Files.Interaction.Apply_Input_Action
           (Own, Settings, "",
            (Kind => Files.Input_Actions.Context_Menu_Command_Input_Action, Menu_Command => Command),
            Guikit.Input.No_Modifiers, Result);
      end Choose;

      --  What Ctrl+C puts on the system clipboard.
      procedure Copies (Expected : String; Message : String) is
      begin
         Files.Model.Clipboard.Clear_System_Request (Own);
         Press (Guikit.Input.Key_C, Control);
         Files_Suite.Support.Assert_Equal (Files.Model.Clipboard.System_Request_Text (Own), Expected, Message);
         Assert (Files.Model.Clipboard.System_Request_Pending (Own) = (Expected /= ""), Message & ", asked for");
      end Copies;
   begin
      QL.Open (Source, Text_Of ("notes.txt"));
      Files.Controller.Open_Preview_Window (Source, Own, Settings);
      Copies ("", "nothing selected is nothing copied");

      --  Pressed and dragged, forwards and back past the press.
      Click (4, 0);
      Assert (not QL.Has_Selection (Own), "a click selects nothing yet");
      Click (9, 0, Extend => True);
      Copies ("two_3", "a drag selects up to the pointer");
      Assert (Files.Model.Clipboard.Paths (Own).Is_Empty, "the file itself is not copied");
      Click (4, 2, Extend => True);
      Copies ("two_3 four" & Break & Break & "last", "over lines, an empty one too");
      Click (0, 0, Extend => True);
      Copies ("one ", "and back before the press");
      Assert ((for some Rect of
                 Files.Rendering.Build_Frame_Commands
                   (Files.Rendering.Testing.Build_Snapshot (Own), Width, Height, LH).Overlay_Rectangles =>
                 Rect.Color = Guikit.Draw.Syntax_Selection_Color and then Rect.Width = 4 * Cell),
              "it is marked");

      --  The lines are numbered; a press on a number selects its line, a drag
      --  from it whole lines.
      declare
         Snap  : constant Files.Rendering.View_Snapshot := Files.Rendering.Testing.Build_Snapshot (Own);
         Panel : constant Files.Rendering.Layouts.Dialogs.Quick_Look_Layout :=
           Files.Rendering.Layouts.Dialogs.Calculate_Quick_Look_Layout
             (Files.Rendering.Layouts.Calculate_Layout (Snap, Width, Height, LH), LH,
              Whole => Snap.Preview_Window, Sound => False);
         Area  : constant Files.Rendering.Layouts.Dialogs.Preview_Text_Box :=
           Files.Rendering.Layouts.Dialogs.Preview_Text_Area (Snap.Quick_Look, Panel, LH);

         --  A press on the number in a row, or dragged on to it.
         procedure On_Number (Row : Natural; Extend : Boolean := False) is
            Action : Files.Input_Actions.Input_Action :=
              Files.Events.Translate_Click
                (Snapshot => Snap, Frame => Files.Rendering.Build_Frame_Commands (Snap, Width, Height, LH),
                 X => Panel.Content_X + 1, Y => Panel.Content_Y + Row * LH + LH / 2,
                 Width => Width, Height => Height, Line_Height => LH);
         begin
            Assert (Files.Quick_Look."=" (Action.Unit, Files.Quick_Look.By_Line), "a number stands for its line");
            Action.Extend_To_Spot := Extend;
            Files.Interaction.Apply_Input_Action (Own, Settings, "", Action, Guikit.Input.No_Modifiers, Result);
         end On_Number;
      begin
         Assert (Area.Numbers = 2 * Cell and then Area.X = Panel.Content_X + Area.Numbers
                 and then Area.X + Area.Width = Panel.Content_X + Panel.Content_Width,
                 "the numbers and the text share the panel");
         Assert ((for some Piece of Files.Rendering.Build_Frame_Commands (Snap, Width, Height, LH).Overlay_Text =>
                    To_String (Piece.Text) = "3" and then Piece.X = Panel.Content_X
                    and then Piece.Color = Guikit.Draw.Syntax_Comment_Color),
                 "a line has its number beside it");
         On_Number (2);
         Copies ("last line", "a click on a number selects its line");
         On_Number (0, Extend => True);
         Copies ("one two_3 four" & Break & Break & "last line", "a drag from it whole lines");
      end;

      --  By word and by line, and on by them; Shift goes on from a press.
      Click (6, 0, Files.Quick_Look.By_Word);
      Copies ("two_3", "a double click selects the word");
      Click (11, 0, Extend => True);
      Copies ("two_3 four", "a drag from it whole words");
      Click (6, 0, Files.Quick_Look.By_Line);
      Copies ("one two_3 four", "a third click the line");
      Click (4, 2);
      Assert (not QL.Has_Selection (Own), "a click elsewhere clears it");
      Click (0, 2, Held => Shift);
      Copies ("last", "Shift selects from the click before");

      --  Escape: the selection first, then as before.
      Press (Guikit.Input.Key_Escape);
      Assert (QL.Is_Open (Own) and then not QL.Has_Selection (Own), "Escape clears what is selected first");

      --  Ctrl+A is the text's, in the search field the field's.
      Press (Guikit.Input.Key_A, Control);
      Copies ("one two_3 four" & Break & Break & "last line", "Ctrl+A selects all of it");
      Press (Guikit.Input.Key_F, Control);
      Files.Interaction.Append_Text (Own, Settings, "", "two", Result);
      Click (0, 0);
      Assert (Files.Model.Focus (Own) = Files.UI_Types.Focus_None and then QL.Search_Text (Own) = "two",
              "a press on the text takes the keyboard from the search, which stays");
      Press (Guikit.Input.Key_F, Control);
      Press (Guikit.Input.Key_A, Control);
      Assert (not QL.Has_Selection (Own), "in the search field Ctrl+A is the field's");
      Press (Guikit.Input.Key_Escape);

      --  The context menu's two commands.
      Right_Click;
      Assert (Files.Model.Context_Menu.Target_Of (Own) = Files.UI_Types.Context_Menu_Preview, "it has a menu");
      Assert (not Files.Commands.Status.Is_Enabled (Files.Commands.Copy_Selected_Items_Command, Own),
              "with nothing selected Copy is greyed out");
      Choose (Files.Commands.Select_All_Command);
      Assert (QL.Has_Selection (Own) and then not Files.Model.Context_Menu.Is_Open (Own), "Select All selects it");
      Right_Click;
      Assert (QL.Has_Selection (Own), "a right click keeps what is selected");
      Files.Model.Clipboard.Clear_System_Request (Own);
      Choose (Files.Commands.Copy_Selected_Items_Command);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Clipboard.System_Request_Text (Own), "one two_3 four" & Break & Break & "last line",
         "Copy copies it");

      --  Another file begins with nothing selected; an image has no text.
      QL.Open (Own, Text_Of ("other.txt"));
      Assert (not QL.Has_Selection (Own), "another file has nothing selected");
      declare
         Image : Files.Quick_Look.Quick_Look_Content;
      begin
         Image.Kind := Files.Quick_Look.Image_Content;
         QL.Open (Own, Image);
      end;
      Assert (Action_At (1, 1).Kind = Files.Input_Actions.No_Input_Action, "an image has no text to press");
      Press (Guikit.Input.Key_A, Control);
      Assert (not QL.Has_Selection (Own), "nor to select");
   end Test_Quick_Look_Selection;
