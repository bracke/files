with Files.Preference_Types;
with Files_Suite.Support.Models;
separate (Files_Suite.Keyboard)
   --  Ctrl + wheel zooms the shown view's icons (Apply_Icon_Zoom), a step a
   --  notch, held to the range, each view keeping its own zoom and the
   --  window's text its size.
   procedure Test_Icon_Zoom (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Files.Preference_Types;
      Model    : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Result   : Files.Interaction.Interaction_Result;
   begin
      Files.Model.Set_View_Mode (Model, Large_Icons);
      Files.Interaction.Apply_Icon_Zoom (Model, Settings, "", 3, Save_Now => False, Result => Result);
      Files_Suite.Support.Assert_Equal
        (Settings.Icon_Zoom (Large_Icons), 100 + 3 * Files.Settings.Icon_Zoom_Step, "three notches up zoom in");
      Assert (Result.Settings_Changed, "a zoom reports a settings change");
      Files_Suite.Support.Assert_Equal
        (Settings.Icon_Zoom (Details), Files.Settings.Default_Icon_Zoom, "another view keeps its zoom");
      Files_Suite.Support.Assert_Equal
        (Settings.Font_Pixel_Size, Files.Settings.Default_Font_Pixel_Size, "the window's text keeps its size");

      Files.Interaction.Apply_Icon_Zoom (Model, Settings, "", 1_000, Save_Now => False, Result => Result);
      Files_Suite.Support.Assert_Equal
        (Settings.Icon_Zoom (Large_Icons), Files.Settings.Max_Icon_Zoom, "zooming in stops at the largest");

      Files.Model.Set_View_Mode (Model, Details);
      Files.Interaction.Apply_Icon_Zoom (Model, Settings, "", -1_000, Save_Now => False, Result => Result);
      Files_Suite.Support.Assert_Equal
        (Settings.Icon_Zoom (Details), Files.Settings.Min_Icon_Zoom, "zooming out stops at the smallest");
      Files_Suite.Support.Assert_Equal
        (Settings.Icon_Zoom (Large_Icons), Files.Settings.Max_Icon_Zoom, "the large icons' zoom stays");
   end Test_Icon_Zoom;
