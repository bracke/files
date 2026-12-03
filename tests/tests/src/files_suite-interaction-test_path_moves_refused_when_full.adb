with Files.Controller.Testing;
with Files.Settings.Testing;
with Files.Settings.Path_References.Testing;
with Files.Model.Recent;
with Files.Preference_Types;
with Files.Settings.Path_References;
separate (Files_Suite.Interaction)
   --  Labels following a move that would make the settings file too big to
   --  load are refused whole, like any settings change: the labels stay, the
   --  error line says why, and later saves are not blocked.
   procedure Test_Path_Moves_Refused_When_Full (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model    : Files.Model.Window_Model;
      Longer   : constant String := "/" & [1 .. 400 => 'x'];
      Followed : Boolean;
   begin
      for Index in 1 .. 3_000 loop
         Files.Settings.Path_References.Testing.Set_Label (Settings, "/d/f" & Index'Image, Files.Preference_Types.Gray);
      end loop;
      Assert (Files.Settings.Testing.Loadable (Settings), "3000 labels fit");
      Files.Model.Initialize (Model, "/", Files.Items.Item_Vectors.Empty_Vector, "/");
      Files.Model.Recent.Note_Path_Move (Model, "/d", Longer);
      Followed := Files.Controller.Testing.Follow_Path_Moves (Model, Settings, "");
      Assert (not Followed, "a move the settings file cannot hold is not followed");
      Assert (Files.Settings.Path_References.Testing.Label_Of (Settings,
        "/d/f" & Integer'(1)'Image) = Files.Preference_Types.Gray,
              "the labels stay where they were");
      Assert (Files.Settings.Testing.Loadable (Settings), "the settings still load");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Last_Error_Key (Model), "error.settings.full", "the error line says why");
   end Test_Path_Moves_Refused_When_Full;
