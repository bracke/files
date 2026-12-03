with Files.Controller;
with Files.Application.Windows.Testing;
with Files.Settings.Storage;
with Files.Preference_Types;
with Files_Suite.Support.Disk;
separate (Files_Suite.Drags)
   procedure Test_Column_Resize_Persists_On_Release (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Path     : constant String := Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "column-resize.conf");
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model    : Files.Model.Window_Model;
      Result   : Files.Interaction.Interaction_Result;
      Changed  : Boolean := False;
      Origin_X : constant := 600;
      Origin_W : constant := 120;
   begin
      if Ada.Directories.Exists (Path) then
         Ada.Directories.Delete_File (Path);
      end if;
      Files.Model.Initialize
        (Model, Files_Suite.Support.Disk.Root, Files.Items.Item_Vectors.Empty_Vector, Files_Suite.Support.Disk.Root,
         Default_View_Mode => Files.Preference_Types.Details);

      --  Several pointer moves of one drag change the width in memory only.
      for Step in 1 .. 5 loop
         Files.Interaction.Apply_Column_Resize
           (Model, Settings, Files.Preference_Types.Size_Column,
            Origin_X     => Origin_X,
            Origin_Width => Origin_W,
            Current_X    => Origin_X - 10 * Step,
            Result       => Result,
            Line_Height  => Line);
         Changed := Changed or else Result.Settings_Changed;
         Assert (not Ada.Directories.Exists (Path), "a resize move does not write the settings file");
      end loop;
      Assert (Changed, "the drag's moves report a width change");
      Files_Suite.Support.Assert_Equal
        (Settings.Column_Widths (Files.Preference_Types.Size_Column),
         Origin_W + 50,
         "the last move's width is live in memory");

      --  Releasing the button writes the final width once.
      Files.Interaction.End_Column_Resize (Model, Settings, Path, Changed);
      Assert (Ada.Directories.Exists (Path), "the drag's end writes the settings file");
      declare
         Reloaded : constant Files.Settings.Settings_Parse_Result := Files.Settings.Storage.Load_File (Path);
      begin
         Assert (Reloaded.Success, "the persisted settings file reloads cleanly");
         Files_Suite.Support.Assert_Equal
           (Reloaded.Settings.Column_Widths (Files.Preference_Types.Size_Column),
            Origin_W + 50,
            "the settings file holds the drag's final width");
      end;
      Ada.Directories.Delete_File (Path);

      --  A drag that never changed a width writes nothing.
      Files.Interaction.End_Column_Resize (Model, Settings, Path, Changed => False);
      Assert (not Ada.Directories.Exists (Path), "a drag without a width change writes nothing");

      --  A window closed while a drag is still under way (the button never
      --  released) writes the width its moves put in force, in the window's
      --  one closing write.
      Changed := False;
      for Step in 1 .. 3 loop
         Files.Interaction.Apply_Column_Resize
           (Model, Settings, Files.Preference_Types.Size_Column,
            Origin_X     => Origin_X,
            Origin_Width => Origin_W,
            Current_X    => Origin_X + 10 * Step,
            Result       => Result,
            Line_Height  => Line);
         Changed := Changed or else Result.Settings_Changed;
      end loop;
      Assert (Changed and then not Ada.Directories.Exists (Path), "a second drag moves the width in memory only");
      Files.Controller.End_Window (Model, Settings, Path, Width => 0, Height => 0, Dragged => Changed);
      Assert (Ada.Directories.Exists (Path), "closing mid-drag writes the settings file");
      declare
         Reloaded : constant Files.Settings.Settings_Parse_Result := Files.Settings.Storage.Load_File (Path);
      begin
         Assert (Reloaded.Success, "the closing write reloads cleanly");
         Files_Suite.Support.Assert_Equal
           (Reloaded.Settings.Column_Widths (Files.Preference_Types.Size_Column),
            Origin_W - 30,
            "the closing write holds the width the cut-short drag left in force");
      end;
      Ada.Directories.Delete_File (Path);

      --  The window's release passes its drag on: one still under way that
      --  changed a width is written; one not under way, or that changed
      --  nothing, is not.
      Files.Application.Windows.Testing.Release_With_Column_Drag
        (Model, Settings, Path, Active => False, Changed => True);
      Assert (not Ada.Directories.Exists (Path), "a window with no drag under way writes nothing as it goes");
      Files.Application.Windows.Testing.Release_With_Column_Drag
        (Model, Settings, Path, Active => True, Changed => False);
      Assert (not Ada.Directories.Exists (Path), "a drag that changed no width writes nothing as its window goes");
      Files.Application.Windows.Testing.Release_With_Column_Drag
        (Model, Settings, Path, Active => True, Changed => True);
      Assert (Ada.Directories.Exists (Path), "a window released mid-drag writes the width its drag left in force");
      Files_Suite.Support.Assert_Equal
        (Files.Settings.Storage.Load_File (Path).Settings.Column_Widths (Files.Preference_Types.Size_Column),
         Origin_W - 30, "the release's write holds the dragged width");
      Ada.Directories.Delete_File (Path);
   end Test_Column_Resize_Persists_On_Release;
