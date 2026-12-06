with Files.UI_Types;
with Files.Settings.Path_References.Testing;
with Files.Preference_Types;
with Files.Model.Label_Picker;
with Files.Settings.Path_References;
with Files_Suite.Support.Disk;
separate (Files_Suite.Keyboard)
   procedure Test_Color_Label_Picker_Keyboard (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Result   : Files.Interaction.Interaction_Result;
      Dir      : constant String := Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "label-kbd");
      One      : constant String := Files_Suite.Support.Disk.Join (Dir, "a.txt");
      Model    : Files.Model.Window_Model;
   begin
      Files_Suite.Support.Disk.Reset_Root;
      Ada.Directories.Create_Path (Dir);
      Files_Suite.Support.Disk.Write_File (One, "a");
      Model := Loaded_Model (Dir);
      Files.Model.Selection.Select_All_Visible (Model);

      Files.Model.Label_Picker.Open (Model);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Label_Picker.Highlight (Model),
         Files.UI_Types.Clear_Swatch,
         "the picker opens on the clear swatch");

      --  Arrows move the highlight, clamped to the 1 .. Swatch_Count range.
      Files.Interaction.Handle_Key
        (Model, Settings, "", Guikit.Input.Key_Right, Guikit.Input.No_Modifiers, Result);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Label_Picker.Highlight (Model),
         Files.UI_Types.Swatch_Count,
         "Right stays clamped at the last swatch");
      Files_Suite.Support.Assert_Equal (Natural (Files.UI_Types.Swatch_Count), 8, "seven colors and the clear swatch");
      for Step in 1 .. 4 loop
         Files.Interaction.Handle_Key
           (Model, Settings, "", Guikit.Input.Key_Left, Guikit.Input.No_Modifiers, Result);
      end loop;
      Files_Suite.Support.Assert_Equal (Files.Model.Label_Picker.Highlight (Model), 4, "four Lefts land on swatch 4");

      --  Home and End jump to the first and the last swatch, as in every
      --  overlay's list; End then Home lands back on 4 by the arrows.
      Files.Interaction.Handle_Key (Model, Settings, "", Guikit.Input.Key_End, Guikit.Input.No_Modifiers, Result);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Label_Picker.Highlight (Model), Files.UI_Types.Swatch_Count, "End lands on the last swatch");
      Files.Interaction.Handle_Key (Model, Settings, "", Guikit.Input.Key_Home, Guikit.Input.No_Modifiers, Result);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Label_Picker.Highlight (Model), 1, "Home lands on the first swatch");
      for Step in 1 .. 3 loop
         Files.Interaction.Handle_Key
           (Model, Settings, "", Guikit.Input.Key_Right, Guikit.Input.No_Modifiers, Result);
      end loop;
      Files_Suite.Support.Assert_Equal
        (Files.Model.Label_Picker.Highlight (Model), 4, "three Rights land on swatch 4");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Label_Picker.Highlight_Color (Model),
         Files.Preference_Types.Green,
         "swatch 4 chooses Green");

      --  Enter applies the highlighted color to the whole selection and closes.
      Files.Interaction.Handle_Key
        (Model, Settings, "", Guikit.Input.Key_Return, Guikit.Input.No_Modifiers, Result);
      Assert (not Files.Model.Label_Picker.Is_Open (Model), "Enter closes the picker");
      Files_Suite.Support.Assert_Equal
        (Files.Settings.Path_References.Testing.Label_Of (Settings, One),
         Files.Preference_Types.Green,
         "Enter applies the highlighted color to the selection");
   end Test_Color_Label_Picker_Keyboard;
