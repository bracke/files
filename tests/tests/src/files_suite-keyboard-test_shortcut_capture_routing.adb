with Files.Preference_Types;
with Files_Suite.Support.Full_Settings;
with Files.Commands.Keymap_Settings;
with Files.Settings.Testing;
with Files.Commands.Testing;
with Files.Overlays;
with Files.Model.Settings_Pane;
with Files_Suite.Support.Guards;
with Files_Suite.Support.Disk;
with Files_Suite.Support.Models;
separate (Files_Suite.Keyboard)
   --  With a settings Shortcut row armed, the key seam routes the next physical
   --  chord to capture (rebinding the live keymap) rather than acting on it, and
   --  Escape cancels, Backspace unbinds, and Delete resets to the built-in
   --  default -- exercising Files.Controller.Capture_Settings_Shortcut end to end.
   procedure Test_Shortcut_Capture_Routing (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  Clears the overrides this test sets, on an assertion failure too.
      Shortcuts : Files_Suite.Support.Guards.Shortcut_Guard;
      pragma Unreferenced (Shortcuts);
      use type Guikit.Input.Key_Code;
      use type Files.Commands.Shortcut;
      Path : constant String :=
        Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "capture.conf");
      Cmd  : constant Files.Commands.Command_Id := Files.Commands.Select_Small_Icons_Command;

      procedure Press
        (Model    : in out Files.Model.Window_Model;
         Settings : in out Files.Settings.Settings_Model;
         Key      : Guikit.Input.Key_Code;
         Mods     : Guikit.Input.Modifier_Set);

      --  Open the pane, jump to the last (Shortcuts) section, and arm its first
      --  row (Select_Small_Icons) by pressing Return on it, as the keyboard
      --  does. Leaves the model capturing.
      procedure Open_And_Arm
        (Model    : in out Files.Model.Window_Model;
         Settings : in out Files.Settings.Settings_Model)
      is
         Result : Files.Interaction.Interaction_Result;
         Rects  : Guikit.Draw.Rectangle_Command_Vectors.Vector;
         Text   : Guikit.Draw.Text_Command_Vectors.Vector;
         Nodes  : Guikit.Draw.Accessibility_Node_Vectors.Vector;
      begin
         Files.Interaction.Handle_Key
           (Model => Model, Settings => Settings, Settings_Path => Path,
            Key => Guikit.Input.Key_Comma, Modifiers => Ctrl,
            Result => Result);
         Files.Overlays.Build_Settings_Frame
           (Model => Model, Region => (X => 0, Y => 0, Width => 600, Height => 500,
                     Clip_Width => 600, Clip_Height => 500, Line_Height => 20), Focused => True,
            Rectangles => Rects, Text => Text, Accessibility => Nodes);
         Files.Model.Settings_Pane.Set_Active_Section (Model, Natural'Last);
         Assert (not Files.Model.Settings_Pane.Is_Capturing (Model), "no row is armed before Return");
         Press (Model, Settings, Guikit.Input.Key_Return, Guikit.Input.No_Modifiers);
      end Open_And_Arm;

      procedure Press
        (Model    : in out Files.Model.Window_Model;
         Settings : in out Files.Settings.Settings_Model;
         Key      : Guikit.Input.Key_Code;
         Mods     : Guikit.Input.Modifier_Set)
      is
         Result : Files.Interaction.Interaction_Result;
      begin
         Files.Interaction.Handle_Key
           (Model => Model, Settings => Settings, Settings_Path => Path,
            Key => Key, Modifiers => Mods, Result => Result);
      end Press;
   begin
      Files_Suite.Support.Disk.Reset_Root;

      --  (1) A chord captured while armed rebinds the live keymap.
      declare
         Model    : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
         Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      begin
         Files.Commands.Testing.Reset_Shortcut_Overrides;
         Open_And_Arm (Model, Settings);
         Assert (Files.Model.Settings_Pane.Is_Capturing (Model), "the first shortcut row is armed");
         Files_Suite.Support.Assert_Equal
           (Files.Model.Settings_Pane.Capturing_Key (Model),
            "shortcut.view.small",
            "the armed row is the first command's shortcut field");
         Press (Model, Settings, Guikit.Input.Key_5, Ctrl_Shift);
         Assert (not Files.Model.Settings_Pane.Is_Capturing (Model), "capturing a chord disarms the row");
         declare
            SC : constant Files.Commands.Shortcut := Files.Commands.Shortcut_For (Cmd);
         begin
            Assert (SC.Present, "the captured chord rebinds the command in the live keymap (present)");
            Files_Suite.Support.Assert_Equal
              (SC.Key, Guikit.Input.Key_5,
               "the captured chord rebinds the command in the live keymap (key)");
            Assert
              (SC.Modifiers (Guikit.Input.Control_Key),
               "the captured chord rebinds the command in the live keymap (Control)");
            Assert
              (SC.Modifiers (Guikit.Input.Shift_Key),
               "the captured chord rebinds the command in the live keymap (Shift)");
         end;
      end;

      --  (2) Escape cancels capture and leaves the binding untouched.
      declare
         Model    : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
         Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      begin
         Files.Commands.Testing.Reset_Shortcut_Overrides;
         Open_And_Arm (Model, Settings);
         Press (Model, Settings, Guikit.Input.Key_Escape, Guikit.Input.No_Modifiers);
         Assert (not Files.Model.Settings_Pane.Is_Capturing (Model), "Escape disarms the row");
         Assert (Files.Commands.Shortcut_For (Cmd) = Files.Commands.Default_Shortcut_For (Cmd),
                 "Escape leaves the binding at its default");
         --  Escape went to the capture, not to closing the pane: the pane is
         --  still on top and its fields keep the keyboard.
         declare
            use type Files.UI_Types.Input_Overlay;
            use type Files.UI_Types.Focus_Target;
            Top : Files.Model.Input_Overlay;
         begin
            Assert (Files.Model.Topmost_Overlay (Model, Top) and then Top = Files.UI_Types.Settings_Pane_Overlay,
                    "Escape while capturing leaves the settings pane open on top");
            Assert (Files.Model.Focus (Model) = Files.UI_Types.Focus_Settings_Input,
                    "and the pane's fields keep the keyboard focus");
         end;
      end;

      --  (2b) A chord another command is bound to is captured, not acted
      --  on: Ctrl+3 (Details) armed on the first row switches no view.
      declare
         use type Files.Preference_Types.View_Mode;
         Model    : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
         Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
         Mode     : Files.Preference_Types.View_Mode;
         Default  : Files.Preference_Types.View_Mode;
      begin
         Files.Commands.Testing.Reset_Shortcut_Overrides;
         Assert (Files.Commands.Shortcut_For (Files.Commands.Select_Details_Command).Present
                 and then Files.Commands.Shortcut_For (Files.Commands.Select_Details_Command).Key
                   = Guikit.Input.Key_3,
                 "Ctrl+3 is bound to Details by default");
         Mode := Files.Model.View_Mode_Of (Model);
         Assert (Mode /= Files.Preference_Types.Details, "the sample does not already show Details");
         Default := Settings.Default_View;
         Open_And_Arm (Model, Settings);
         Press (Model, Settings, Guikit.Input.Key_3, Ctrl);
         Assert (not Files.Model.Settings_Pane.Is_Capturing (Model), "the bound chord ends the capture");
         Assert (Files.Model.View_Mode_Of (Model) = Mode, "a captured bound chord switches no view");
         Assert (Settings.Default_View = Default, "nor the view the settings hold");
      end;

      --  (3) Backspace unbinds the command.
      declare
         Model    : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
         Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      begin
         Files.Commands.Testing.Reset_Shortcut_Overrides;
         Open_And_Arm (Model, Settings);
         Press (Model, Settings, Guikit.Input.Key_Backspace, Guikit.Input.No_Modifiers);
         Assert (not Files.Commands.Shortcut_For (Cmd).Present,
                 "Backspace unbinds the command");
      end;

      --  (4) Delete resets a rebound command to its built-in default.
      declare
         Model    : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
         Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
         Is_Set   : Boolean;
      begin
         Files.Commands.Testing.Reset_Shortcut_Overrides;
         --  The rebind as settings in force hold it: in the file's
         --  [shortcuts] section and in the live keymap.
         Settings.Shortcut_Overrides.Append
           (Files.Settings.Shortcut_Override'
              (Command => Ada.Strings.Unbounded.To_Unbounded_String (Files.Commands.Identifier (Cmd)),
               Combo   => Ada.Strings.Unbounded.To_Unbounded_String
                 (Files.Commands.Shortcut_Text (Files.Commands.Parse_Shortcut ("control+shift+5")))));
         Files.Commands.Keymap_Settings.Apply_Shortcut_Overrides (Settings);
         Open_And_Arm (Model, Settings);
         Press (Model, Settings, Guikit.Input.Key_Delete, Guikit.Input.No_Modifiers);
         declare
            Ignore : constant Files.Commands.Shortcut := Files.Commands.Testing.Shortcut_Override (Cmd, Is_Set);
         begin
            pragma Unreferenced (Ignore);
            Assert (not Is_Set, "Delete clears the override, resetting to the built-in default");
         end;
         Assert (Files.Commands.Shortcut_For (Cmd) = Files.Commands.Default_Shortcut_For (Cmd),
                 "the command resolves to its default binding after a reset");
         Assert (Settings.Shortcut_Overrides.Is_Empty, "the settings in force drop the override too");
      end;

      --  (5) A rebind whose save the settings file cannot hold is refused,
      --  and the live keymap stays as it was: it follows only an accepted
      --  save.
      declare
         Model    : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
         Settings : Files.Settings.Settings_Model :=
           Files_Suite.Support.Full_Settings.Full
             (Files.Settings.Default_Settings, Files_Suite.Support.Full_Settings.Gray_Labels, "/d/f");
      begin
         Files.Commands.Testing.Reset_Shortcut_Overrides;
         Assert (Files.Settings.Testing.Loadable (Settings), "the settings are full but load");
         Open_And_Arm (Model, Settings);
         Press (Model, Settings, Guikit.Input.Key_5, Ctrl_Shift);
         Assert (Files.Commands.Shortcut_For (Cmd) = Files.Commands.Default_Shortcut_For (Cmd),
                 "a refused rebind leaves the live keymap as it was");
         Assert (Settings.Shortcut_Overrides.Is_Empty, "and the settings in force without it");
         Files_Suite.Support.Assert_Equal
           (Files.Model.Last_Error_Key (Model), "error.settings.full", "the error line says why");
      end;
   end Test_Shortcut_Capture_Routing;
