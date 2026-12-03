separate (Files.Controller)
   procedure Follow_Shortcuts
     (Before : Files.Settings.Settings_Model;
      After  : in out Files.Settings.Settings_Model) is
      use type Files.Settings.Shortcut_Override_Vectors.Vector;
   begin
      if After.Shortcut_Overrides /= Before.Shortcut_Overrides then
         Files.Commands.Keymap_Settings.Apply_Shortcut_Overrides (After);
      end if;
   end Follow_Shortcuts;
