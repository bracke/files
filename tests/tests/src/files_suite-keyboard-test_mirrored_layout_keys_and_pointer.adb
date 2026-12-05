with Files.Application.Window_Policy;
with Files.Controller.Testing;
with Files_Suite.Support.Models;
with Glfw;
with Guikit.Mirroring;
with Guikit.Settings_Panel;
with Files.Commands;
with Files.Model.Settings_Pane;
separate (Files_Suite.Keyboard)
   --  A right-to-left interface draws the window mirrored: the grid fills
   --  from the right, so Right steps back through it and Left on; a focused
   --  text field keeps its reading order, and its arrows are not traded. The
   --  pointer's X is reflected back into the frame as drawn before mirroring.
   procedure Test_Mirrored_Layout_Keys_And_Pointer (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Model    : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Result   : Files.Interaction.Interaction_Result;

      procedure Press (Key : Guikit.Input.Key_Code) is
      begin
         Files.Interaction.Handle_Key
           (Model => Model, Settings => Settings, Settings_Path => "", Key => Key, Result => Result);
      end Press;
   begin
      Guikit.Mirroring.Set_Mirrored_Layout (True);
      Files.Model.Selection.Select_Visible (Model, 2);
      Press (Guikit.Input.Key_Right);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Selected_Index (Model), 1, "Right steps back to the item drawn right of it");
      Press (Guikit.Input.Key_Left);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Selected_Index (Model), 2, "Left steps on to the item drawn left of it");

      Files.Model.Focus_Filter_Input (Model);
      Files.Controller.Testing.Replace_Focused_Text (Model, "abc");
      Press (Guikit.Input.Key_Left);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Text_Cursor_Position (Model), 2, "in a text field Left still moves the caret left");

      Files.Model.Cancel_Focus_Or_Edit (Model);

      --  A text field of the settings pane keeps its reading order too:
      --  Right moves its caret right. A choice still trades its arrows, as
      --  the pane's other controls are laid out mirrored.
      Files_Suite.Support.Discard (Files.Controller.Execute_Non_Settings_Command
        (Files.Commands.Toggle_Settings_Pane_Command, Model, Settings));
      Files.Model.Settings_Pane.Set_Active_Section (Model, 3);
      Files.Model.Settings_Pane.Move_Focus (Model, 1);
      Assert (Files.Model.Settings_Pane.Focused_Kind (Model) in Guikit.Settings_Panel.Choice,
              "the icon-theme choice is focused");
      declare
         Original : constant String := Files.Model.Settings_Pane.Focused_Value (Model);
      begin
         Guikit.Mirroring.Set_Mirrored_Layout (False);
         Press (Guikit.Input.Key_Left);
         declare
            Stepped_Back : constant String := Files.Model.Settings_Pane.Focused_Value (Model);
         begin
            Assert (Stepped_Back /= Original, "unmirrored, Left steps the choice");
            Press (Guikit.Input.Key_Right);
            Files_Suite.Support.Assert_Equal
              (Files.Model.Settings_Pane.Focused_Value (Model), Original, "unmirrored, Right steps it back");
            Guikit.Mirroring.Set_Mirrored_Layout (True);
            Press (Guikit.Input.Key_Right);
            Files_Suite.Support.Assert_Equal
              (Files.Model.Settings_Pane.Focused_Value (Model), Stepped_Back,
               "mirrored, Right on a choice steps it as Left does unmirrored");
         end;
      end;
      Find_Text_Field :
      for Section in 1 .. Files.Model.Settings_Pane.Section_Count (Model) loop
         Files.Model.Settings_Pane.Set_Active_Section (Model, Section);
         for Step in 1 .. 64 loop
            exit Find_Text_Field when Files.Model.Settings_Pane.Focused_Kind (Model) in Guikit.Settings_Panel.Text;
            Files.Model.Settings_Pane.Move_Focus (Model, 1);
         end loop;
      end loop Find_Text_Field;
      Assert (Files.Model.Settings_Pane.Focused_Kind (Model) in Guikit.Settings_Panel.Text,
              "a text field of the pane is found");
      Files.Controller.Testing.Replace_Focused_Text (Model, "abc");
      Press (Guikit.Input.Key_Home);
      Files_Suite.Support.Assert_Equal (Files.Model.Text_Cursor_Position (Model), 0, "Home puts the caret first");
      Press (Guikit.Input.Key_Right);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Text_Cursor_Position (Model), 1, "in a pane's text field Right moves the caret right");
      Press (Guikit.Input.Key_Left);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Text_Cursor_Position (Model), 0, "and Left moves it left");
      Files_Suite.Support.Discard (Files.Controller.Execute_Non_Settings_Command
        (Files.Commands.Toggle_Settings_Pane_Command, Model, Settings));

      Files_Suite.Support.Assert_Equal
        (Files.Application.Window_Policy.Scale_X (10.2, Glfw.Size (100), Glfw.Size (100)), 89,
         "the pointer's column is reflected");
      Files_Suite.Support.Assert_Equal
        (Files.Application.Window_Policy.Scale_X (150.0, Glfw.Size (100), Glfw.Size (100)), 0,
         "a drag held past the shown right edge is past the drawn frame's left edge");
      Files_Suite.Support.Assert_Equal
        (Files.Application.Window_Policy.Scale_X (100.0, Glfw.Size (100), Glfw.Size (100)), 0,
         "the shown right edge itself is the drawn frame's left edge");
      Files_Suite.Support.Assert_Equal
        (Files.Application.Window_Policy.Frame_X (10, 100), 89,
         "a point drawn at a column (an accessibility node's centre) is hit-tested where the frame has it");
      Guikit.Mirroring.Set_Mirrored_Layout (False);
      Files_Suite.Support.Assert_Equal
        (Files.Application.Window_Policy.Scale_X (10.2, Glfw.Size (100), Glfw.Size (100)), 10,
         "unmirrored, the column is the one under the pointer");
      Files_Suite.Support.Assert_Equal
        (Files.Application.Window_Policy.Frame_X (10, 100), 10, "unmirrored, a drawn point is where it is drawn");
   exception
      when others =>
         Guikit.Mirroring.Set_Mirrored_Layout (False);
         raise;
   end Test_Mirrored_Layout_Keys_And_Pointer;
