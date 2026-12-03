with Files.Settings.Path_References.Testing;
with Files.Preference_Types;
with Files.Input_Actions;
with Files.Model.Label_Picker;
with Files.Settings.Path_References;
with Files_Suite.Support.Disk;
separate (Files_Suite.Interaction)
   procedure Test_Color_Label_Picker_Applies_To_Selection (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Result   : Files.Interaction.Interaction_Result;
      Dir      : constant String := Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "label-group");
      One      : constant String := Files_Suite.Support.Disk.Join (Dir, "one.txt");
      Two      : constant String := Files_Suite.Support.Disk.Join (Dir, "two.txt");
      Three    : constant String := Files_Suite.Support.Disk.Join (Dir, "three.txt");
      Model    : Files.Model.Window_Model;
      Open_Cmd : constant Files.Input_Actions.Input_Action :=
        (Kind    => Files.Input_Actions.Command_Input_Action,
         Command => Files.Commands.Set_Color_Label_Command);

      function Choose (Label : Files.Preference_Types.Color_Label) return Files.Input_Actions.Input_Action is
      begin
         return
           (Kind       => Files.Input_Actions.Label_Picker_Choice_Input_Action,
            Label      => Label);
      end Choose;
   begin
      Files_Suite.Support.Disk.Reset_Root;
      Ada.Directories.Create_Path (Dir);
      Files_Suite.Support.Disk.Write_File (One, "a");
      Files_Suite.Support.Disk.Write_File (Two, "b");
      Files_Suite.Support.Disk.Write_File (Three, "c");

      --  Open the picker on a multi-selection via the command seam.
      Model := Loaded_Model (Dir);
      Files.Model.Selection.Select_All_Visible (Model);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Selected_Count (Model),
         3,
         "all three files are selected before labeling");
      Files.Interaction.Apply_Input_Action
        (Model, Settings, "", Open_Cmd, Guikit.Input.No_Modifiers, Result);
      Assert (Files.Model.Label_Picker.Is_Open (Model), "the set-label command opens the picker");

      --  Choosing a color labels every selected item and closes the picker.
      Files.Interaction.Apply_Input_Action
        (Model, Settings, "", Choose (Files.Preference_Types.Green), Guikit.Input.No_Modifiers, Result);
      Assert (not Files.Model.Label_Picker.Is_Open (Model), "choosing a swatch closes the picker");
      Files_Suite.Support.Assert_Equal
        (Files.Settings.Path_References.Testing.Label_Of (Settings, One),
         Files.Preference_Types.Green,
         "the first item is labeled green");
      Files_Suite.Support.Assert_Equal
        (Files.Settings.Path_References.Testing.Label_Of (Settings, Two),
         Files.Preference_Types.Green,
         "the second item is labeled green");
      Files_Suite.Support.Assert_Equal
        (Files.Settings.Path_References.Testing.Label_Of (Settings, Three),
         Files.Preference_Types.Green,
         "the third item is labeled green");
      Assert (Result.Settings_Changed, "labeling reports a settings change");

      --  A delayed choice from the closed picker is inert. In particular, it
      --  must not relabel the selection if another event was already queued.
      Files.Interaction.Apply_Input_Action
        (Model, Settings, "", Choose (Files.Preference_Types.Red),
         Guikit.Input.No_Modifiers, Result);
      Assert (not Files.Model.Label_Picker.Is_Open (Model),
              "a stale choice does not reopen the picker");
      Files_Suite.Support.Assert_Equal
        (Files.Settings.Path_References.Testing.Label_Of (Settings, One),
         Files.Preference_Types.Green,
         "a stale choice does not relabel the selection");

      --  Choosing None clears every selected item's label.
      Files.Model.Label_Picker.Open (Model);
      Files.Interaction.Apply_Input_Action
        (Model, Settings, "", Choose (Files.Preference_Types.No_Label), Guikit.Input.No_Modifiers, Result);
      Files_Suite.Support.Assert_Equal
        (Files.Settings.Path_References.Testing.Label_Of (Settings, One),
         Files.Preference_Types.No_Label,
         "None clears the first label");
      Files_Suite.Support.Assert_Equal
        (Files.Settings.Path_References.Testing.Label_Of (Settings, Two),
         Files.Preference_Types.No_Label,
         "None clears the second label");
      Files_Suite.Support.Assert_Equal
        (Files.Settings.Path_References.Testing.Label_Of (Settings, Three),
         Files.Preference_Types.No_Label,
         "None clears the third label");

      --  A mixed selection (one already labeled differently) all takes the
      --  chosen color.
      Files.Settings.Path_References.Testing.Set_Label (Settings, Two, Files.Preference_Types.Red);
      Files.Model.Label_Picker.Open (Model);
      Files.Interaction.Apply_Input_Action
        (Model, Settings, "", Choose (Files.Preference_Types.Blue), Guikit.Input.No_Modifiers, Result);
      Files_Suite.Support.Assert_Equal
        (Files.Settings.Path_References.Testing.Label_Of (Settings, One),
         Files.Preference_Types.Blue,
         "the first item becomes blue");
      Files_Suite.Support.Assert_Equal
        (Files.Settings.Path_References.Testing.Label_Of (Settings, Two),
         Files.Preference_Types.Blue,
         "the previously red item is overwritten to blue");
      Files_Suite.Support.Assert_Equal
        (Files.Settings.Path_References.Testing.Label_Of (Settings, Three),
         Files.Preference_Types.Blue,
         "the third item becomes blue");
   end Test_Color_Label_Picker_Applies_To_Selection;
