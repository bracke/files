with Ada.Strings.Unbounded;
with Files.Localization;
with Files.Overlays;
with Files.Model.Settings_Pane;
with Files_Suite.Support.Disk;
with Files_Suite.Support.Models;
separate (Files_Suite.Keyboard)
   --  The font row is a dropdown: its open list has the keys, the typed
   --  letters and the wheel; a choice alone changes the font, and is saved.
   procedure Test_Settings_Font_Dropdown (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Ada.Strings.Unbounded;
      package Pane renames Files.Model.Settings_Pane;
      Path     : constant String :=
        Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "font.conf");
      Model    : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Result   : Files.Interaction.Interaction_Result;
      Rects    : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text     : Guikit.Draw.Text_Command_Vectors.Vector;
      Nodes    : Guikit.Draw.Accessibility_Node_Vectors.Vector;

      procedure Press
        (Key  : Guikit.Input.Key_Code;
         Mods : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers) is
      begin
         Files.Interaction.Handle_Key
           (Model => Model, Settings => Settings, Settings_Path => Path,
            Key => Key, Modifiers => Mods, Result => Result);
         Files.Overlays.Build_Settings_Frame
           (Model => Model, Region => (X => 0, Y => 0, Width => 600, Height => 500,
                        Clip_Width => 600, Clip_Height => 500, Line_Height => 20), Focused => True,
            Rectangles => Rects, Text => Text, Accessibility => Nodes);
      end Press;

      --  The option the keyboard is on, as the open list shows it.
      function On_Option return String is
      begin
         for Node of Nodes loop
            if Node.Role = Guikit.Draw.Role_List_Item and then Node.Focused then
               return To_String (Node.Name);
            end if;
         end loop;
         return "";
      end On_Option;
   begin
      Files_Suite.Support.Disk.Reset_Root;
      --  A chosen font no longer installed is listed too, by its file name:
      --  two options whatever this machine has.
      Settings.Font_Path := To_Unbounded_String ("/gone/zz Old.ttf");
      Press (Guikit.Input.Key_Comma, Ctrl);
      --  The font is among the third section's, the appearance.
      Press (Guikit.Input.Key_Tab, Ctrl);
      Press (Guikit.Input.Key_Tab, Ctrl);
      for Step in 1 .. 50 loop
         exit when Pane.Focused_Kind (Model) = Guikit.Settings_Panel.Dropdown;
         Press (Guikit.Input.Key_Tab);
      end loop;
      Assert (Pane.Focused_Kind (Model) = Guikit.Settings_Panel.Dropdown, "the font row is a dropdown");

      Press (Guikit.Input.Key_Space);
      Assert (Pane.List_Is_Open (Model) and then Result.Clear_Pending_Text, "Space opens it and is not also typed");
      Assert (On_Option = "zz Old.ttf", "on the chosen font");
      Press (Guikit.Input.Key_Home);
      Assert (On_Option = Files.Localization.Text ("settings.font.automatic"), "Home goes to automatic");
      Assert (To_String (Settings.Font_Path) = "/gone/zz Old.ttf", "moving through the list changes no font");
      Files.Interaction.Append_Text (Model, Settings, Path, "z", Result);
      Press (Guikit.Input.Key_Left);
      Assert (On_Option = "zz Old.ttf", "a typed letter goes to the font it begins");
      Press (Guikit.Input.Key_Home);
      Press (Guikit.Input.Key_Escape);
      Assert (not Pane.List_Is_Open (Model) and then Pane.Is_Open (Model)
              and then Pane.Focused_Value (Model) = "/gone/zz Old.ttf",
              "Escape closes the list, not the settings, and keeps the font");

      Press (Guikit.Input.Key_Return);
      Press (Guikit.Input.Key_Home);
      Press (Guikit.Input.Key_Return);
      Assert (not Pane.List_Is_Open (Model) and then To_String (Settings.Font_Path) = "",
              "Enter chooses the highlighted font, in force at once");
      Press (Guikit.Input.Key_Escape);
      Assert (not Pane.Is_Open (Model), "with the list closed Escape closes the settings");
   end Test_Settings_Font_Dropdown;
