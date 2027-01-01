with Files_Suite.Support.Models;
separate (Files_Suite.Keyboard)
   --  Enter, Space, Delete and Backspace with nothing selected do nothing and
   --  say nothing: such a key is easily meant for another window. A command
   --  chosen otherwise, or by a chord, says that nothing is selected, and
   --  selecting something by any way takes that back -- but no other error.
   procedure Test_Keys_Without_Selection (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Empty_Key : constant String := "error.selection.empty";
      Settings  : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model     : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
      Result    : Files.Interaction.Interaction_Result;
      type Key_List is array (Positive range <>) of Guikit.Input.Key_Code;
      X, Y      : Natural;
      Found     : Boolean;

      procedure Press (Key : Guikit.Input.Key_Code; Modifiers : Guikit.Input.Modifier_Set) is
      begin
         Files.Interaction.Handle_Key
           (Model         => Model,
            Settings      => Settings,
            Settings_Path => "",
            Key           => Key,
            Modifiers     => Modifiers,
            Result        => Result);
      end Press;

      --  Nothing selected, and a command that said so.
      procedure Say_Nothing_Selected (How : String) is
      begin
         Files.Model.Selection.Clear (Model);
         Press (Guikit.Input.Key_C, Ctrl);
         Files_Suite.Support.Assert_Equal
           (Files.Model.Last_Error_Key (Model), Empty_Key, "Ctrl+C says that nothing is selected, before " & How);
      end Say_Nothing_Selected;

      procedure Expect_No_Error (How : String) is
      begin
         Assert (Files.Model.Selection.Selected_Count (Model) > 0, How & " selects something");
         Files_Suite.Support.Assert_Equal
           (Files.Model.Last_Error_Key (Model), "", How & " takes the message back");
      end Expect_No_Error;
   begin
      for Key of Key_List'
        [Guikit.Input.Key_Return, Guikit.Input.Key_Space, Guikit.Input.Key_Delete, Guikit.Input.Key_Backspace]
      loop
         Files.Model.Selection.Clear (Model);
         Press (Key, Guikit.Input.No_Modifiers);
         Files_Suite.Support.Assert_Equal
           (Files.Model.Last_Error_Key (Model), "", "a bare key with nothing selected says nothing");
         Assert
           (Result.Status = Files.Controller.Controller_Ignored,
            "a bare key with nothing selected is ignored");
      end loop;

      Item_Center (Model, 1, X, Y, Found);
      Assert (Found, "the first item is laid out");

      Say_Nothing_Selected ("a click");
      Click (Model, Settings, X, Y, Guikit.Input.No_Modifiers, Result);
      Expect_No_Error ("a click");
      Say_Nothing_Selected ("a Ctrl+click");
      Click (Model, Settings, X, Y, Ctrl, Result);
      Expect_No_Error ("a Ctrl+click");
      Say_Nothing_Selected ("an arrow key");
      Press (Guikit.Input.Key_Down, Guikit.Input.No_Modifiers);
      Expect_No_Error ("an arrow key");
      Say_Nothing_Selected ("Ctrl+A");
      Press (Guikit.Input.Key_A, Ctrl);
      Expect_No_Error ("Ctrl+A");
      Say_Nothing_Selected ("a rubber band");
      Files.Model.Selection.Select_Visible_Set (Model, [1, 2]);
      Expect_No_Error ("a rubber band");
      Say_Nothing_Selected ("a typed name");
      Files.Model.Selection.Type_Ahead_Input (Model, "a", Found);
      Assert (Found, "an item's name begins with what was typed");
      Expect_No_Error ("a typed name");

      --  Any other error outlives a selection.
      Files.Model.Set_Error (Model, "error.trash.failed");
      Click (Model, Settings, X, Y, Guikit.Input.No_Modifiers, Result);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Last_Error_Key (Model), "error.trash.failed", "a click leaves another error standing");
   end Test_Keys_Without_Selection;
