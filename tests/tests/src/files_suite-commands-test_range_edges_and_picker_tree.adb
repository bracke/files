with Files.Rendering;
with Files.Text_Case.Testing;
with Files.Preference_Types;
with Files.Model.Tree_Panel;
with Files_Suite.Support.Models;
with Files.Text_Case;

separate (Files_Suite.Commands)
   procedure Test_Range_Edges_And_Picker_Tree (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Shift    : constant Guikit.Input.Modifier_Set :=
        [Guikit.Input.Shift_Key => True, others => False];
      Model    : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
      Result   : Files.Controller.Controller_Result;
      pragma Unreferenced (Result);

      function U8 (Text : Wide_Wide_String) return String is
        (Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Encode (Text));
   begin
      --  Matching folds every script's case, not just Latin-1, and a name
      --  that is not UTF-8 still matches by its bytes.
      Assert
        (Files.Text_Case.Testing.Contains_Case_Insensitive (U8 ("ПРИВЕТ мир"), U8 ("привет")),
         "Cyrillic, Polish and Greek names match case-insensitively (Cyrillic)");
      Assert
        (Files.Text_Case.Testing.Contains_Case_Insensitive (U8 ("ŁÓDŹ.txt"), U8 ("łódź")),
         "Cyrillic, Polish and Greek names match case-insensitively (Polish)");
      Assert
        (Files.Text_Case.Testing.Contains_Case_Insensitive (U8 ("ΕΛΛΆΔΑ"), U8 ("ελλάδα")),
         "Cyrillic, Polish and Greek names match case-insensitively (Greek)");
      Assert (Files.Text_Case.Testing.Contains_Case_Insensitive ("BAD" & Character'Val (16#FF#) & ".txt", "bad"),
              "a name that is not UTF-8 still matches");
      --  Fold_Case composes through I18N's normalization data; without it a
      --  decomposed name silently stops matching, so its absence fails here.
      Assert (I18N.Normalization.Available, "the Unicode normalization data is found");
      Assert (Files.Text_Case.Testing.Contains_Case_Insensitive
                ("cafe" & Character'Val (16#CC#) & Character'Val (16#81#) & ".txt", U8 ("café")),
              "a decomposed name matches the composed letters typed");

      --  Shift+Up on the first item would wrap to the last and select all.
      Files.Model.Set_View_Mode (Model, Files.Preference_Types.Details);
      Files.Model.Selection.Select_Visible (Model, 1);
      Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Up, Shift);
      Assert
        (Files.Model.Selection.Selected_Count (Model) = 1 and then Files.Model.Selection.Selected_Index (Model) = 1,
              "Shift+Up on the first item selects nothing more");
      Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Down, Shift);
      Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Down, Shift);
      Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Down, Shift);
      Assert (Files.Model.Selection.Selected_Count (Model) = Files.Model.Visible_Count (Model)
              and then Files.Model.Selection.Selected_Index (Model) = Files.Model.Visible_Count (Model),
              "Shift+Down grows the range to the last item and stops there");
      Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Down);
      Files_Suite.Support.Assert_Equal (Files.Model.Selection.Selected_Index (Model), 1, "a plain arrow still wraps");

      --  Shift with End and Home extends from where the selection began.
      declare
         use Files.Model.Selection;
         Ctrl  : constant Guikit.Input.Modifier_Set := [Guikit.Input.Control_Key => True, others => False];
         Count : constant Natural := Files.Model.Visible_Count (Model);
      begin
         Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_End, Shift);
         Assert (Selected_Count (Model) = Count and then Selected_Index (Model) = Count,
                 "Shift+End selects to the last item:" & Selected_Count (Model)'Image);
         Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Home, Shift);
         Assert (Selected_Count (Model) = 1 and then Selected_Index (Model) = 1,
                 "Shift+Home brings the range back to where it began:" & Selected_Count (Model)'Image);

         --  Ctrl with an arrow moves the keyboard cursor, not the selection;
         --  Ctrl+Space selects what is there, or takes it out.
         Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Down, Ctrl);
         Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Down, Ctrl);
         Assert (Cursor_Is_Detached (Model) and then Keyboard_Cursor (Model) = 3
                 and then Selected_Count (Model) = 1 and then Selected_Index (Model) = 1,
                 "Ctrl+Down twice: the cursor on the third item, the selection as it was:"
                 & Keyboard_Cursor (Model)'Image);
         Assert (Files.Rendering.Build_Snapshot (Model, Settings).Cursor_Visible_Index = 3,
                 "and the frame is told where to draw it");
         Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Space, Ctrl);
         Assert (Selected_Count (Model) = 2 and then Keyboard_Cursor (Model) = 3,
                 "Ctrl+Space adds the item at the cursor, which stays:" & Selected_Count (Model)'Image);
         Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Space, Ctrl);
         Assert (Selected_Count (Model) = 1 and then Selected_Index (Model) = 1 and then Keyboard_Cursor (Model) = 3,
                 "and again takes it out");
         Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Up, Ctrl);
         Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Up, Ctrl);
         Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Up, Ctrl);
         Assert (Keyboard_Cursor (Model) = 1, "the cursor stops at the first item, it does not wrap");
         Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_End, Ctrl);
         Assert (Keyboard_Cursor (Model) = Count and then Selected_Index (Model) = 1, "Ctrl+End takes it to the last");

         --  A plain arrow goes on from the cursor and selects, ending it; a
         --  Shift one ranges from where the selection began to there.
         Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Up);
         Assert (not Cursor_Is_Detached (Model) and then Selected_Count (Model) = 1
                 and then Selected_Index (Model) = Count - 1,
                 "a plain arrow moves from the cursor:" & Selected_Index (Model)'Image);
         Select_Visible (Model, 1);
         Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Down, Ctrl);
         Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Down, Shift);
         Assert (Selected_Count (Model) = 3 and then Selected_Index (Model) = 3,
                 "Shift+Down from the cursor selects from the first item to below it:" & Selected_Count (Model)'Image);
         Select_Visible (Model, 1);
      end;

      --  Copy To on an already open folder tree leaves it open when the pick
      --  ends; a tree the pick opened closes again.
      Files.Model.Selection.Select_Visible (Model, 1);
      Result := Files.Controller.Execute_Non_Settings_Command
        (Files.Commands.Toggle_Folder_Tree_Command, Model, Settings);
      Assert (Files.Model.Tree_Panel.Is_Open (Model), "the folder tree is open");
      Result := Files.Controller.Execute_Non_Settings_Command (Files.Commands.Copy_To_Command, Model, Settings);
      Assert (Files.Model.Tree_Panel.Pick_Is_Active (Model), "Copy To starts picking a destination");
      Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Escape);
      Assert (not Files.Model.Tree_Panel.Pick_Is_Active (Model) and then Files.Model.Tree_Panel.Is_Open (Model),
              "Escape ends the pick and keeps the tree the user had open");
      Result := Files.Controller.Execute_Non_Settings_Command
        (Files.Commands.Copy_To_Command, Model, Settings);
      Result := Files.Controller.Execute_Non_Settings_Command
        (Files.Commands.Toggle_Folder_Tree_Command, Model, Settings);
      Assert (not Files.Model.Tree_Panel.Pick_Is_Active (Model) and then Files.Model.Tree_Panel.Is_Open (Model),
              "the picker's Cancel keeps it too");
      Result := Files.Controller.Execute_Non_Settings_Command
        (Files.Commands.Toggle_Folder_Tree_Command, Model, Settings);
      Result := Files.Controller.Execute_Non_Settings_Command (Files.Commands.Copy_To_Command, Model, Settings);
      Assert (Files.Model.Tree_Panel.Is_Open (Model), "Copy To opens a closed tree to pick in");
      Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Escape);
      Assert (not Files.Model.Tree_Panel.Is_Open (Model), "and closes it again when the pick ends");
   end Test_Range_Edges_And_Picker_Tree;
