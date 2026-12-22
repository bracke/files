with Files.Preference_Types;
with Files.Settings.Storage;
with Files.Model.Sort_Menu;
with Files_Suite.Support.Disk;
with Files_Suite.Support.Models;
separate (Files_Suite.Keyboard)
   --  Ctrl+'=' / Ctrl+'+' enlarge, Ctrl+'-' shrinks, and Ctrl+0 resets the
   --  shown view's icons, clamped to the supported range, through the key
   --  seam; the text keeps its size.
   procedure Test_Keyboard_Zoom (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Model    : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Result   : Files.Interaction.Interaction_Result;
      Step     : constant := Files.Settings.Icon_Zoom_Step;
      Default  : constant := Files.Settings.Default_Icon_Zoom;

      --  The zoom of the view the window shows: large icons, set below.
      function Zoom_Now return Natural is (Settings.Icon_Zoom (Files.Preference_Types.Large_Icons));

      procedure Zoom
        (Key : Guikit.Input.Key_Code; Mods : Guikit.Input.Modifier_Set; Path : String := ""; Held : Boolean := False)
      is
      begin
         Files.Interaction.Handle_Key
           (Model             => Model,
            Settings          => Settings,
            Settings_Path     => Path,
            Key               => Key,
            Modifiers         => Mods,
            Result            => Result,
            Repeated          => Held);
      end Zoom;
   begin
      Files.Model.Set_View_Mode (Model, Files.Preference_Types.Large_Icons);
      Files_Suite.Support.Assert_Equal (Zoom_Now, Default, "the icons start at their own size");

      Zoom (Guikit.Input.Key_Equal, Ctrl);
      Files_Suite.Support.Assert_Equal (Zoom_Now, Default + Step, "Ctrl+Equal enlarges the icons a step");
      Assert (Result.Settings_Changed, "the growing zoom reports a settings change");
      Files_Suite.Support.Assert_Equal
        (Settings.Font_Pixel_Size, Files.Settings.Default_Font_Pixel_Size, "the text keeps its size");
      Files_Suite.Support.Assert_Equal
        (Settings.Icon_Zoom (Files.Preference_Types.Details), Default, "another view keeps its zoom");

      Zoom (Guikit.Input.Key_Equal, Ctrl_Shift);
      Files_Suite.Support.Assert_Equal (Zoom_Now, Default + 2 * Step, "Ctrl+Plus (Shift+Ctrl+Equal) also enlarges");

      Zoom (Guikit.Input.Key_Minus, Ctrl);
      Files_Suite.Support.Assert_Equal (Zoom_Now, Default + Step, "Ctrl+Minus shrinks the icons a step");

      Settings.Icon_Zoom (Files.Preference_Types.Large_Icons) := 240;
      Zoom (Guikit.Input.Key_0, Ctrl);
      Files_Suite.Support.Assert_Equal (Zoom_Now, Default, "Ctrl+0 gives the icons their own size again");
      Assert (Result.Settings_Changed, "the reset reports a settings change");

      --  Clamp at the maximum: growing past the ceiling makes no change.
      Settings.Icon_Zoom (Files.Preference_Types.Large_Icons) := Files.Settings.Max_Icon_Zoom;
      Zoom (Guikit.Input.Key_Equal, Ctrl);
      Files_Suite.Support.Assert_Equal (Zoom_Now, Files.Settings.Max_Icon_Zoom, "Ctrl+Equal stops at the largest");
      Assert (not Result.Settings_Changed, "a no-op zoom at the ceiling reports no settings change");

      --  Clamp at the minimum: shrinking past the floor makes no change.
      Settings.Icon_Zoom (Files.Preference_Types.Large_Icons) := Files.Settings.Min_Icon_Zoom;
      Zoom (Guikit.Input.Key_Minus, Ctrl);
      Files_Suite.Support.Assert_Equal (Zoom_Now, Files.Settings.Min_Icon_Zoom, "Ctrl+Minus stops at the smallest");
      Assert (not Result.Settings_Changed, "a no-op zoom at the floor reports no settings change");

      --  Zoom is background UI state and must obey the same ownership rule as
      --  scrolling, clicks, and drops while a modal overlay is open.
      Settings.Icon_Zoom (Files.Preference_Types.Large_Icons) := Default;
      Files.Model.Sort_Menu.Toggle (Model);
      Zoom (Guikit.Input.Key_Equal, Ctrl);
      Files_Suite.Support.Assert_Equal (Zoom_Now, Default, "an input-owning overlay blocks keyboard zoom behind it");
      Assert (not Result.Settings_Changed, "blocked keyboard zoom reports no settings change");
      Assert
        (Result.Clear_Pending_Text,
         "a blocked zoom chord still consumes its parallel character event");
      Assert (Files.Model.Sort_Menu.Is_Open (Model), "blocked zoom leaves the owning overlay open");
      --  The wheel zooms through the seam the window calls, so the overlay
      --  keeps it from zooming too (the window decides nothing).
      Result := (others => <>);
      Files.Interaction.Apply_Icon_Zoom (Model, Settings, "", 2, Save_Now => False, Result => Result);
      Files_Suite.Support.Assert_Equal (Zoom_Now, Default, "an input-owning overlay blocks wheel zoom behind it");
      Assert (not Result.Settings_Changed, "blocked wheel zoom reports no settings change");
      Files.Model.Sort_Menu.Close (Model);

      --  A settings file that cannot be written still takes the change (the
      --  failed save is reported, not undone).
      Files_Suite.Support.Disk.Reset_Root;
      Files_Suite.Support.Disk.Write_File (Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root,
                                                                          "not-a-folder"), "x");
      Zoom (Guikit.Input.Key_Equal, Ctrl,
            Path => Files_Suite.Support.Disk.Join
              (Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "not-a-folder"), "settings.conf"));
      Files_Suite.Support.Assert_Equal (Zoom_Now, Default + Step, "an unsaved zoom still changes the icons");
      Assert (Result.Settings_Changed, "and still reports the settings change");

      --  A held chord: the press writes the file, its repeats put each zoom
      --  in force and leave the writing to the window once the keys rest.
      Files_Suite.Support.Disk.Reset_Root;
      Settings.Icon_Zoom (Files.Preference_Types.Large_Icons) := Default;
      declare
         Path : constant String := Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "zoom.conf");
      begin
         Zoom (Guikit.Input.Key_Equal, Ctrl, Path => Path);
         Assert (Ada.Directories.Exists (Path)
                 and then not Files.Model.Held_Save_Is_Deferred (Model),
                 "the press is written at once");
         Ada.Directories.Delete_File (Path);
         for Repeat in 1 .. 3 loop
            Zoom (Guikit.Input.Key_Equal, Ctrl, Path => Path, Held => True);
            Assert (Result.Settings_Changed and then Files.Model.Held_Save_Is_Deferred (Model),
                    "a repeat puts the zoom in force and defers its save, as a held settings step does");
         end loop;
         Files_Suite.Support.Assert_Equal (Zoom_Now, Default + 4 * Step, "every repeat enlarges the icons");
         Assert (not Ada.Directories.Exists (Path), "no repeat writes the file");
         --  The keys rest: the one held-settings save writes what is in
         --  force, once.
         Files.Controller.Persist_Held_Settings (Model, Settings, Path);
         Assert (Ada.Directories.Exists (Path) and then not Files.Model.Held_Save_Is_Deferred (Model),
                 "the held save writes the zoom once the keys rest");
         declare
            Read : constant Files.Settings.Settings_Parse_Result := Files.Settings.Storage.Load_File (Path);
         begin
            Files_Suite.Support.Assert_Equal
              (Read.Settings.Icon_Zoom (Files.Preference_Types.Large_Icons), Default + 4 * Step,
               "the zoom in force is written");
         end;
      end;
   end Test_Keyboard_Zoom;
