with Files_Suite.Support.Full_Settings;
with Files.Controller.Testing;
with Files.Settings.Testing;
with Files.Settings.Path_References.Testing;
with Files.Model.Recent;
with Files.Preference_Types;
with Files.Settings.Path_References;
separate (Files_Suite.Interaction)
   --  Labels following a move that would make the settings file too big to
   --  load are refused whole, like any settings change: the error line says
   --  why, and the paths the move left are forgotten instead -- the items
   --  are no longer there, and a label left on an old path would pass to a
   --  new file made there. Later saves are not blocked.
   procedure Test_Path_Moves_Refused_When_Full (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : Files.Settings.Settings_Model :=
        Files_Suite.Support.Full_Settings.With_Entries
          (Files.Settings.Default_Settings, Files_Suite.Support.Full_Settings.Gray_Labels, 3_000, "/d/f");
      Model    : Files.Model.Window_Model;
      Longer   : constant String := "/" & [1 .. 400 => 'x'];
      Followed : Boolean;
   begin
      Assert (Files.Settings.Testing.Loadable (Settings), "3000 labels fit");
      Files.Model.Initialize (Model, "/", Files.Items.Item_Vectors.Empty_Vector, "/");
      Files.Model.Recent.Note_Path_Move (Model, "/d", Longer);
      Followed := Files.Controller.Testing.Follow_Path_Moves (Model, Settings, "");
      Assert (not Followed, "a move the settings file cannot hold is not followed");
      Assert (Files.Settings.Path_References.Testing.Label_Of (Settings,
        "/d/f" & Integer'(1)'Image) = Files.Preference_Types.No_Label
              and then Files.Settings.Path_References.Testing.Label_Of (Settings,
                "/d/f" & Integer'(3_000)'Image) = Files.Preference_Types.No_Label,
              "the labels on the paths the move left are forgotten, the first and the last");
      Assert (Files.Settings.Path_References.Testing.Label_Of (Settings,
        Longer & "/f" & Integer'(1)'Image) = Files.Preference_Types.No_Label,
              "and do not follow it");
      Assert (Files.Settings.Testing.Loadable (Settings), "the settings still load");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Last_Error_Key (Model), "error.settings.full", "the error line says why");
      --  The refused move is not left queued to be refused again with
      --  every later save.
      Assert (Files.Model.Recent.Take_Path_Moves (Model).Is_Empty, "the refused move is not kept queued");

      --  A later change that fits takes: a label, and a move to a shorter
      --  folder.
      Files.Settings.Path_References.Testing.Set_Label (Settings, "/d/g", Files.Preference_Types.Gray);
      Files.Model.Recent.Note_Path_Move (Model, "/d", "/e");
      Followed := Files.Controller.Testing.Follow_Path_Moves (Model, Settings, "");
      Assert (Followed, "a later move the settings file can hold is followed");
      Assert (Files.Settings.Path_References.Testing.Label_Of (Settings, "/e/g") = Files.Preference_Types.Gray,
              "the label follows the later move");
      Assert (Files.Settings.Testing.Loadable (Settings), "and the settings still load");
   end Test_Path_Moves_Refused_When_Full;
