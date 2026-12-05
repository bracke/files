with Files.Commands.Testing;
with Files.Commands.Keymap_Settings;
separate (Files_Suite.Settings)
   --  Resetting a command whose built-in secondary another command now holds
   --  leaves that chord with its new owner: Redo gets Ctrl+Shift+Z back, not
   --  Ctrl+Y from under the command bound to it. A command bound to Ctrl+Y
   --  in the pane (before Redo in the catalog or after it) keeps it through
   --  a save and two loads: Redo shows no Ctrl+Y and what is written is the
   --  same each time.
   procedure Test_Shortcut_Reset_Keeps_Taken_Secondary (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Commands.Shortcut;
      Ctrl : constant Guikit.Input.Modifier_Set := [Guikit.Input.Control_Key => True, others => False];
      Ctrl_Shift : constant Guikit.Input.Modifier_Set :=
        [Guikit.Input.Control_Key | Guikit.Input.Shift_Key => True, others => False];
      Map : Files.Commands.Keymap := Files.Commands.Default_Keymap;
      type Taker_List is array (Positive range <>) of Files.Commands.Command_Id;
      --  One before Redo in the catalog, one after it.
      Takers : constant Taker_List :=
        [Files.Commands.Navigate_Trash_Command, Files.Commands.Toggle_Folder_Tree_Command];
   begin
      Files.Commands.Testing.Set_Shortcut_Override
        (Map, Files.Commands.Redo_Command, (True, Guikit.Input.Key_R, Ctrl_Shift));
      Files.Commands.Testing.Set_Shortcut_Override
        (Map, Files.Commands.Toggle_Folder_Tree_Command, (True, Guikit.Input.Key_Y, Ctrl));
      Files.Commands.Testing.Clear_Shortcut_Override (Map, Files.Commands.Redo_Command);
      Assert
        (Files.Commands.Testing.Find_By_Shortcut (Map, Guikit.Input.Key_Y, Ctrl)
         = Files.Commands.Toggle_Folder_Tree_Command,
         "Ctrl+Y stays with the command it was bound to");
      Assert
        (Files.Commands.Shortcut_For (Map, Files.Commands.Redo_Command)
           = Files.Commands.Default_Shortcut_For (Files.Commands.Redo_Command),
         "Redo is back on its default primary");
      Assert (not Files.Commands.Secondary_Shortcut_For (Map, Files.Commands.Redo_Command).Present,
              "without the secondary that is now taken");

      --  With the chord free again, a reset brings the secondary back.
      Files.Commands.Testing.Clear_Shortcut_Override (Map, Files.Commands.Toggle_Folder_Tree_Command);
      Files.Commands.Testing.Clear_Shortcut_Override (Map, Files.Commands.Redo_Command);
      Assert (Files.Commands.Testing.Find_By_Shortcut (Map, Guikit.Input.Key_Y, Ctrl) = Files.Commands.Redo_Command,
              "a free secondary returns with the reset");

      for Taker of Takers loop
         declare
            use type Files.Commands.Keymap;
            use type Files.Settings.Shortcut_Override_Vectors.Vector;
            Edited : Files.Commands.Keymap := Files.Commands.Default_Keymap;
            Taken  : constant Files.Commands.Rebind_Outcome :=
              Files.Commands.Rebind (Edited, Taker, (True, Guikit.Input.Key_Y, Ctrl));
            Saved  : constant Files.Settings.Shortcut_Override_Vectors.Vector :=
              Files.Commands.Keymap_Settings.Overrides_Of (Edited);
            Loaded : constant Files.Commands.Keymap := Files.Commands.Keymap_Settings.Keymap_Of (Saved);
            Again  : constant Files.Settings.Shortcut_Override_Vectors.Vector :=
              Files.Commands.Keymap_Settings.Overrides_Of (Loaded);
            Label  : constant String := " (" & Files.Commands.Identifier (Taker) & ")";
         begin
            Assert (Files.Commands."=" (Taken, Files.Commands.Rebound), "the pane binds Ctrl+Y" & Label);
            Assert (Files.Commands.Testing.Find_By_Shortcut (Loaded, Guikit.Input.Key_Y, Ctrl) = Taker,
                    "the loaded keymap keeps Ctrl+Y on the command it was bound to" & Label);
            Assert (not Files.Commands.Secondary_Shortcut_For (Loaded, Files.Commands.Redo_Command).Present
                    and then Files.Commands.Shortcut_For (Loaded, Files.Commands.Redo_Command)
                      /= (True, Guikit.Input.Key_Y, Ctrl),
                    "Redo shows no Ctrl+Y after the load" & Label);
            Assert (Loaded = Edited, "the load gives back the keymap saved" & Label);
            Assert (Again = Saved
                    and then Files.Commands.Keymap_Settings.Overrides_Of
                      (Files.Commands.Keymap_Settings.Keymap_Of (Again)) = Saved,
                    "what is written is the same across two round trips" & Label);
         end;
      end loop;
   end Test_Shortcut_Reset_Keeps_Taken_Secondary;
