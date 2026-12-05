with Files.Text_Basics;
with Files.Settings.Path_References.Testing;
with Files.Settings.Storage.Testing;
separate (Files_Suite.Settings)
   --  Storage.Merged_Settings, the merge a save makes, on settings alone:
   --  a scalar this process changed keeps its value and every other takes
   --  the file's; a mapping key, a favorite, a label and a shortcut this
   --  process added, removed or changed is applied to the file's; the
   --  recent items it opened come first, then the file's, capped; and
   --  whether persistence is refused stays this process's.
   procedure Test_Merged_Settings_Rules (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Preference_Types.Color_Label;
      package Refs renames Files.Settings.Path_References;

      function U (Text : String) return Unbounded_String renames To_Unbounded_String;
      function P (Name : String) return String is (Join (Root, Name));

      Base   : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Mine   : Files.Settings.Settings_Model;
      Theirs : Files.Settings.Settings_Model;
      Result : Files.Settings.Settings_Model;

      function Combo_Of (Settings : Files.Settings.Settings_Model; Command : String) return String is
      begin
         for Override of Settings.Shortcut_Overrides loop
            if To_String (Override.Command) = Command then
               return To_String (Override.Combo);
            end if;
         end loop;
         return "";
      end Combo_Of;

      function Favorite (Settings : Files.Settings.Settings_Model; Index : Positive) return String is
        (To_String (Refs.Favorite_Paths (Settings) (Index)));
      function Recent (Settings : Files.Settings.Settings_Model; Index : Positive) return String is
        (To_String (Refs.Recent_Paths (Settings) (Index)));
   begin
      Base.Extension_Filetypes.Include ("log", "text/x-log");
      Base.Extension_Filetypes.Include ("cfg", "text/x-config");
      Refs.Testing.Add_Favorite (Base, P ("kept"));
      Refs.Testing.Add_Favorite (Base, P ("dropped-here"));
      Refs.Add_Recent (Base, P ("old"));
      Refs.Testing.Set_Label (Base, P ("labelled"), Files.Preference_Types.Red);
      Base.Shortcut_Overrides.Append
        (Files.Settings.Shortcut_Override'(Command => U ("edit.undo"), Combo => U ("ctrl+k")));

      Mine := Base;
      Theirs := Base;

      --  This process: shows hidden files, remaps cfg, drops a favorite and
      --  adds one, opens two items, relabels, rebinds Undo, cannot persist.
      Mine.Show_Hidden_Files := True;
      Mine.Extension_Filetypes.Include ("cfg", "text/x-mine");
      Refs.Toggle_Favorite_Path (Mine, P ("dropped-here"));
      Refs.Toggle_Favorite_Path (Mine, P ("mine"));
      Refs.Note_Recent (Mine, P ("opened-1"));
      Refs.Note_Recent (Mine, P ("opened-2"));
      Refs.Testing.Set_Label (Mine, P ("labelled"), Files.Preference_Types.Blue);
      Mine.Shortcut_Overrides.Replace_Element
        (1, Files.Settings.Shortcut_Override'(Command => U ("edit.undo"), Combo => U ("ctrl+j")));
      Mine.Persistence_Refused := True;

      --  The other process: changes the view, remaps log, adds a favorite,
      --  a recent item and a label, and binds Redo.
      Theirs.Default_View := Files.Preference_Types.Details;
      Theirs.Extension_Filetypes.Include ("log", "text/x-theirs");
      Refs.Toggle_Favorite_Path (Theirs, P ("theirs"));
      Refs.Note_Recent (Theirs, P ("their-open"));
      Refs.Testing.Set_Label (Theirs, P ("their-label"), Files.Preference_Types.Green);
      Theirs.Shortcut_Overrides.Append
        (Files.Settings.Shortcut_Override'(Command => U ("edit.redo"), Combo => U ("ctrl+e")));

      Result := Files.Settings.Storage.Testing.Merged_Settings (Base, Mine, Theirs);

      Assert (Result.Show_Hidden_Files, "a scalar this process changed keeps its value");
      Assert (Result.Default_View = Files.Preference_Types.Details, "a scalar only the file changed is the file's");
      Assert (Result.Extension_Filetypes.Element ("cfg") = "text/x-mine"
              and then Result.Extension_Filetypes.Element ("log") = "text/x-theirs",
              "a mapping merges key by key");
      Assert (Natural (Refs.Favorite_Paths (Result).Length) = 3
              and then Favorite (Result, 1) = P ("kept")
              and then Favorite (Result, 2) = P ("theirs")
              and then Favorite (Result, 3) = P ("mine"),
              "favorites: the file's in its order without what this process removed, its additions after");
      Assert (Natural (Refs.Recent_Paths (Result).Length) = 4
              and then Recent (Result, 1) = P ("opened-2")
              and then Recent (Result, 2) = P ("opened-1")
              and then Recent (Result, 3) = P ("their-open")
              and then Recent (Result, 4) = P ("old"),
              "recent items: what this process opened first, then the file's");
      Assert (Refs.Testing.Label_Of (Result, P ("labelled")) = Files.Preference_Types.Blue
              and then Refs.Testing.Label_Of (Result, P ("their-label")) = Files.Preference_Types.Green,
              "labels merge by path");
      Assert (Combo_Of (Result, "edit.undo") = "ctrl+j" and then Combo_Of (Result, "edit.redo") = "ctrl+e",
              "shortcut overrides merge by command");
      Assert (Result.Persistence_Refused, "whether persistence is refused stays this process's");

      --  The recent list stays capped however many each side opened.
      Mine := Base;
      Theirs := Base;
      for Index in 1 .. Files.Settings.Max_Recent_Items loop
         Refs.Note_Recent (Mine, P ("mine-" & Files.Text_Basics.Natural_Text (Index)));
         Refs.Note_Recent (Theirs, P ("theirs-" & Files.Text_Basics.Natural_Text (Index)));
      end loop;
      Result := Files.Settings.Storage.Testing.Merged_Settings (Base, Mine, Theirs);
      Assert (Natural (Refs.Recent_Paths (Result).Length) = Files.Settings.Max_Recent_Items,
              "the merged recent items are capped");
      Assert (Recent (Result, 1) = P ("mine-" & Files.Text_Basics.Natural_Text (Files.Settings.Max_Recent_Items)),
              "this process's freshest open leads the merged recent items");

      --  Nothing changed on either side: the merge is the file's.
      Result := Files.Settings.Storage.Testing.Merged_Settings (Base, Base, Base);
      Assert (Files.Settings.Same_Content (Result, Base), "merging unchanged settings changes nothing");
   end Test_Merged_Settings_Rules;
