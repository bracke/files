with Files_Suite.Support.Full_Settings;
with Files.Settings.Testing;
with Files.Controller.Testing;
with Files.Settings.Path_References;
separate (Files_Suite.Operations)
   --  Settings that already would not load (another writer got them there)
   --  still take a small change in memory: refusing every later change would
   --  only lock the user out. A change that makes loadable settings
   --  unloadable is still refused.
   procedure Test_Commit_When_Already_Unloadable (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  As many favorites as still load, then one more through the edit
      --  the user makes.
      Settings : Files.Settings.Settings_Model :=
        Files_Suite.Support.Full_Settings.Full
          (Files.Settings.Default_Settings, Files_Suite.Support.Full_Settings.Favorites, "/nowhere/");
      Model    : Files.Model.Window_Model;
      Saved    : Files.Settings.Settings_Write_Result;
      pragma Unreferenced (Saved);
   begin
      Files.Model.Initialize (Model, Root, Files.Items.Item_Vectors.Empty_Vector, Root);
      Assert (Files.Settings.Testing.Loadable (Settings), "the full settings still load");
      Files.Settings.Path_References.Toggle_Favorite_Path (Settings, "/nowhere/ one more");
      Assert (not Files.Settings.Testing.Loadable (Settings), "the settings no longer load");
      Saved := Files.Controller.Testing.Commit_Settings
        (Model, Settings, (Settings with delta Font_Pixel_Size => Settings.Font_Pixel_Size + 1), "");
      Assert (Settings.Font_Pixel_Size = Files.Settings.Default_Settings.Font_Pixel_Size + 1,
              "a zoom is still taken");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Last_Error_Key (Model), "error.settings.full", "the error line says it is not saved");
   end Test_Commit_When_Already_Unloadable;
