with Files.Commands.Testing;
with Files.Commands.Keymap_Settings;
with Files_Suite.Support.Guards;
separate (Files_Suite.Settings)
   --  Shortcut overrides read from settings are bound by the keymap's rules
   --  (Commands.Rebind), as an edit in the pane is: overrides merged from
   --  two processes that put two commands on one chord leave it with the
   --  one first in the catalog, whatever their order, the other keeping
   --  its default binding, or none when that is held; what is written back
   --  loads back as the keymap in force (a command left unbound so writes
   --  its unbind, one that fell back to its default writes no entry); an
   --  override equal to the default is no override; and a chord one entry
   --  gives up is free for another, whatever their order.
   procedure Test_Loaded_Shortcuts_Follow_The_Rules (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      package GI renames Guikit.Input;
      use type Files.Commands.Shortcut;
      use type Files.Commands.Keymap;

      Ctrl : constant GI.Modifier_Set := [GI.Control_Key => True, others => False];

      function Override (Command, Combo : String) return Files.Settings.Shortcut_Override is
        ((Command => To_Unbounded_String (Command),
          Combo   => To_Unbounded_String (Files.Commands.Shortcut_Text (Files.Commands.Parse_Shortcut (Combo)))));

      function Map_Of (Overrides : Files.Settings.Shortcut_Override_Vectors.Vector) return Files.Commands.Keymap is
        (Files.Commands.Keymap_Settings.Keymap_Of (Overrides));

      --  Whether Overrides_Of (Map) holds an entry for Command.
      function Stored (Map : Files.Commands.Keymap; Command : String) return Boolean is
      begin
         for Entry_Value of Files.Commands.Keymap_Settings.Overrides_Of (Map) loop
            if To_String (Entry_Value.Command) = Command then
               return True;
            end if;
         end loop;
         return False;
      end Stored;

      --  The combo written for Command in Overrides, or "" when none is.
      function Written
        (Overrides : Files.Settings.Shortcut_Override_Vectors.Vector; Command : String) return String is
      begin
         for Entry_Value of Overrides loop
            if To_String (Entry_Value.Command) = Command then
               return To_String (Entry_Value.Combo);
            end if;
         end loop;
         return "";
      end Written;

      Overrides : Files.Settings.Shortcut_Override_Vectors.Vector;
      Map       : Files.Commands.Keymap;
   begin
      --  Two commands merged onto Ctrl+K: whichever is listed first, the
      --  one first in the catalog keeps it.
      for Undo_First in Boolean loop
         Overrides.Clear;
         if Undo_First then
            Overrides.Append (Override ("edit.undo", "control+k"));
            Overrides.Append (Override ("file.delete_selected", "control+k"));
         else
            Overrides.Append (Override ("file.delete_selected", "control+k"));
            Overrides.Append (Override ("edit.undo", "control+k"));
         end if;
         Map := Map_Of (Overrides);
         Assert (Files.Commands.Testing.Find_By_Shortcut (Map, GI.Key_K, Ctrl)
                 = Files.Commands.Delete_Selected_Items_Command,
                 "the command first in the catalog keeps the merged chord (undo first: " & Undo_First'Image & ")");
         Assert (Files.Commands.Shortcut_For (Map, Files.Commands.Undo_Command)
                 = Files.Commands.Default_Shortcut_For (Files.Commands.Undo_Command),
                 "the clashing one keeps its default binding (undo first: " & Undo_First'Image & ")");
         Assert (Stored (Map, "file.delete_selected") and then not Stored (Map, "edit.undo"),
                 "only the override in force is written back (undo first: " & Undo_First'Image & ")");
         declare
            Shortcuts : Files_Suite.Support.Guards.Shortcut_Guard;
            pragma Unreferenced (Shortcuts);
            Loaded : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
            Kept   : Files.Settings.Shortcut_Override_Vectors.Vector;
         begin
            Loaded.Shortcut_Overrides := Overrides;
            Files.Commands.Keymap_Settings.Apply_Shortcut_Overrides (Loaded);
            Assert (Natural (Loaded.Shortcut_Overrides.Length) = 1
                    and then Written (Loaded.Shortcut_Overrides, "file.delete_selected")
                      = To_String (Override ("file.delete_selected", "control+k").Combo),
                    "the accepted override, and only it, is written: Delete on Ctrl+K (undo first: "
                    & Undo_First'Image & ")");
            --  What is written loads back as the keymap the merge put in
            --  force.
            Assert (Map_Of (Loaded.Shortcut_Overrides) = Map,
                    "the written overrides load back as the keymap in force (undo first: "
                    & Undo_First'Image & ")");
            --  The clash gone -- Delete's entry taken out of the merged
            --  overrides -- Undo's own override is accepted: it was
            --  refused for the clash alone.
            for Entry_Value of Overrides loop
               if To_String (Entry_Value.Command) /= "file.delete_selected" then
                  Kept.Append (Entry_Value);
               end if;
            end loop;
            Assert (Natural (Kept.Length) = 1
                    and then Files.Commands.Testing.Find_By_Shortcut (Map_Of (Kept), GI.Key_K, Ctrl)
                      = Files.Commands.Undo_Command,
                    "once the clash is gone Undo takes Ctrl+K (undo first: " & Undo_First'Image & ")");
         end;
      end loop;

      --  Copy takes Undo's default while Undo asks for Cut's chord: Undo is
      --  refused, and its default is Copy's now, whatever the order -- the
      --  accepted entry claims its chord before a refused one falls back.
      --  Left unbound so, Undo writes its unbind back: with no entry it
      --  would load back on its default, Ctrl+Z, and Copy -- refused that
      --  chord then -- would lose the binding it was saved with.
      Assert (Files.Commands.Testing.Find_By_Shortcut (Files.Commands.Default_Keymap, GI.Key_X, Ctrl)
              not in Files.Commands.No_Command | Files.Commands.Undo_Command,
              "Ctrl+X is another command's by default");
      for Undo_First in Boolean loop
         declare
            Shortcuts : Files_Suite.Support.Guards.Shortcut_Guard;
            pragma Unreferenced (Shortcuts);
            Loaded : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
         begin
            Overrides.Clear;
            if Undo_First then
               Overrides.Append (Override ("edit.undo", "control+x"));
               Overrides.Append (Override ("file.copy", "control+z"));
            else
               Overrides.Append (Override ("file.copy", "control+z"));
               Overrides.Append (Override ("edit.undo", "control+x"));
            end if;
            Map := Map_Of (Overrides);
            Assert (Files.Commands.Testing.Find_By_Shortcut (Map, GI.Key_Z, Ctrl)
                    = Files.Commands.Copy_Selected_Items_Command,
                    "Copy has Ctrl+Z (undo first: " & Undo_First'Image & ")");
            Assert (not Files.Commands.Shortcut_For (Map, Files.Commands.Undo_Command).Present,
                    "Undo is left unbound (undo first: " & Undo_First'Image & ")");
            Loaded.Shortcut_Overrides := Overrides;
            Files.Commands.Keymap_Settings.Apply_Shortcut_Overrides (Loaded);
            Assert (Map_Of (Loaded.Shortcut_Overrides) = Map,
                    "what is written back loads back as the keymap in force (undo first: "
                    & Undo_First'Image & ")");
            Assert (Written (Loaded.Shortcut_Overrides, "file.copy")
                      = To_String (Override ("file.copy", "control+z").Combo)
                    and then Stored (Map_Of (Loaded.Shortcut_Overrides), "edit.undo"),
                    "Copy's Ctrl+Z and Undo's unbind are both written (undo first: " & Undo_First'Image & ")");
            Assert (Files.Commands.Find_By_Shortcut (GI.Key_Z, Ctrl) = Files.Commands.Copy_Selected_Items_Command,
                    "the live keymap is the one loaded (undo first: " & Undo_First'Image & ")");
         end;
      end loop;

      --  The reviewer's three-way clash, R = Undo (default Ctrl+Z), A =
      --  Copy, C = Cut (before Undo in the catalog): [Undo = Ctrl+X,
      --  Copy = Ctrl+Z, Cut = Ctrl+X]. Cut keeps Ctrl+X, Copy takes Ctrl+Z,
      --  and Undo -- refused, its default held -- is left unbound. Written
      --  and read again, it is the same keymap.
      declare
         Shortcuts : Files_Suite.Support.Guards.Shortcut_Guard;
         pragma Unreferenced (Shortcuts);
         Loaded : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      begin
         Overrides.Clear;
         Overrides.Append (Override ("edit.undo", "control+x"));
         Overrides.Append (Override ("file.copy", "control+z"));
         Overrides.Append (Override ("file.cut", "control+x"));
         Map := Map_Of (Overrides);
         Loaded.Shortcut_Overrides := Overrides;
         Files.Commands.Keymap_Settings.Apply_Shortcut_Overrides (Loaded);
         Assert (Map_Of (Loaded.Shortcut_Overrides) = Map, "the three-way clash written loads back the same");
         Assert (not Files.Commands.Shortcut_For (Map_Of (Loaded.Shortcut_Overrides), Files.Commands.Undo_Command)
                       .Present,
                 "and Undo stays unbound when read again");
      end;

      --  A refused command whose default is free falls back to it and
      --  writes no entry: once the clash is gone it has its default.
      declare
         Shortcuts : Files_Suite.Support.Guards.Shortcut_Guard;
         pragma Unreferenced (Shortcuts);
         Loaded : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      begin
         Overrides.Clear;
         Overrides.Append (Override ("edit.undo", "control+c"));
         Loaded.Shortcut_Overrides := Overrides;
         Files.Commands.Keymap_Settings.Apply_Shortcut_Overrides (Loaded);
         Assert (Loaded.Shortcut_Overrides.Is_Empty, "a refused override that fell back to its default writes nothing");
      end;

      --  An override equal to the default is no override: the command keeps
      --  its whole default binding, secondary and all.
      Overrides.Clear;
      Overrides.Append (Override ("edit.redo", "control+shift+z"));
      Map := Map_Of (Overrides);
      Assert (not Stored (Map, "edit.redo"), "an override equal to the default is not kept");
      Assert (Files.Commands.Testing.Find_By_Shortcut (Map, GI.Key_Y, Ctrl) = Files.Commands.Redo_Command,
              "and the default's secondary stays");

      --  An override onto another command's default primary is refused.
      Overrides.Clear;
      Overrides.Append (Override ("edit.undo", "control+c"));
      Map := Map_Of (Overrides);
      Assert (Files.Commands.Testing.Find_By_Shortcut (Map, GI.Key_C, Ctrl)
              = Files.Commands.Copy_Selected_Items_Command,
              "Ctrl+C stays Copy's");
      Assert (Files.Commands.Testing.Find_By_Shortcut (Map, GI.Key_Z, Ctrl) = Files.Commands.Undo_Command,
              "Undo keeps its default");

      --  Copy moves off Ctrl+C and Undo takes it: listed in either order,
      --  both hold.
      for Undo_First in Boolean loop
         Overrides.Clear;
         if Undo_First then
            Overrides.Append (Override ("edit.undo", "control+c"));
            Overrides.Append (Override ("file.copy", "control+k"));
         else
            Overrides.Append (Override ("file.copy", "control+k"));
            Overrides.Append (Override ("edit.undo", "control+c"));
         end if;
         Map := Map_Of (Overrides);
         Assert (Files.Commands.Testing.Find_By_Shortcut (Map, GI.Key_C, Ctrl) = Files.Commands.Undo_Command,
                 "a chord another override frees is free for Undo (undo first: " & Undo_First'Image & ")");
         Assert (Files.Commands.Testing.Find_By_Shortcut (Map, GI.Key_K, Ctrl)
                 = Files.Commands.Copy_Selected_Items_Command,
                 "and Copy has its new chord (undo first: " & Undo_First'Image & ")");
      end loop;
   end Test_Loaded_Shortcuts_Follow_The_Rules;
