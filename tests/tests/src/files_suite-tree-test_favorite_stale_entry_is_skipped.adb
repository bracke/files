with Files.Settings.Path_References;
with Files_Suite.Support.Disk;
with Files_Suite.Support.Models;
separate (Files_Suite.Tree)
   procedure Test_Favorite_Stale_Entry_Is_Skipped (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Model    : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Result   : Files.Interaction.Interaction_Result;
      --  In a folder that is missing too, as on a drive not plugged in: such
      --  a favorite is not known to be gone for good, so it stays listed
      --  (one deleted from a folder still there is taken out instead:
      --  Test_Gone_Favorites_Are_Forgotten).
      Stale    : constant String :=
        Files_Suite.Support.Disk.Join
          (Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "unplugged"), "gone");
      Before   : constant String := Files.Model.Current_Path (Model);
      Found    : Boolean;
   begin
      Files_Suite.Support.Disk.Reset_Root;
      Files.Settings.Path_References.Toggle_Favorite_Path (Settings, Stale);

      Open_Favorites_Selector (Model, Settings);
      Assert (Files.Model.Root_Selector.Is_Open (Model), "the selector opens for the stale-favorite test");

      --  Clicking the stale favorite must not raise and must not navigate.
      Click_Root_Row (Model, Settings, Stale, Found, Result);
      Assert (Found, "the stale favorite row is still laid out");
      Files_Suite.Support.Assert_Equal
        (Result.Status,
         Files.Controller.Controller_Ignored,
         "a stale favorite click is skipped");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Current_Path (Model),
         Before,
         "a stale favorite click does not navigate");
      Assert (Files.Model.Root_Selector.Is_Open (Model), "a skipped stale click leaves the selector open");
   end Test_Favorite_Stale_Entry_Is_Skipped;
