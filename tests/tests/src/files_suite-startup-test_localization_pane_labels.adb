with Files.Rendering.Testing;
separate (Files_Suite.Startup)
   procedure Test_Localization_Pane_Labels (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);

      --  A measured folder's contents line holding Count files.
      function Contents_Line (Count : Natural) return String is
        (Files.Rendering.Testing.Folder_Contents_Text
           ((Is_Directory          => True,
             Folder_Size_Available => True,
             Folder_File_Count     => Count,
             Folder_Item_Count     => Count,
             Folder_Size_Bytes     => 3,
             others                => <>)));

      function Starts_With (Text, Head : String) return Boolean is
        (Text'Length >= Head'Length and then Text (Text'First .. Text'First + Head'Length - 1) = Head);
   begin
      --  The plural word follows the count; a locale whose catalog has no
      --  plural message gives none, so the pane falls back to its plain word.
      Files_Suite.Support.Assert_Equal
        (Files.Localization.Count_Text ("info.contents.items.word", 1, "en"), "item", "one item is singular");
      Files_Suite.Support.Assert_Equal
        (Files.Localization.Count_Text ("info.contents.items.word", 3, "en"), "items", "three items are plural");
      Files_Suite.Support.Assert_Equal
        (Files.Localization.Count_Text ("info.contents.items.word", 0, "en"), "items", "no items are plural");
      Files_Suite.Support.Assert_Equal
        (Files.Localization.Count_Text ("info.contents.items.word", 1, "ast"), "",
         "a locale whose catalog lacks the plural message gives no word");
      Files_Suite.Support.Assert_Equal
        (Files.Localization.Count_Text ("missing.plural.key", 1, "en"), "", "a missing message gives no word");
      Assert (Starts_With (Contents_Line (1), "1 item")
              and then not Starts_With (Contents_Line (1), "1 items"),
              "the info pane says 1 item: " & Contents_Line (1));
      Assert (Starts_With (Contents_Line (3), "3 items"), "the info pane says 3 items: " & Contents_Line (3));

      Files_Suite.Support.Assert_Equal
        (Files.Localization.Text ("missing.test.key"),
         "missing.test.key",
         "unknown localization key falls back to key text");
      Files_Suite.Support.Assert_Equal
        (Files.Localization.Text ("info.name"),
         "Name",
         "info pane name label is localized");
      Files_Suite.Support.Assert_Equal
        (Files.Localization.Text ("info.folder_size"),
         "Contents",
         "info pane folder-size label is localized");
      Files_Suite.Support.Assert_Equal
        (Files.Localization.Text ("info.contents.items"),
         "items",
         "info pane folder-size item label is localized");
      Files_Suite.Support.Assert_Equal
        (Files.Localization.Text ("info.contents.total"),
         "total",
         "info pane folder-size total label is localized");
      Files_Suite.Support.Assert_Equal
        (Files.Localization.Text ("status.items"),
         "Items",
         "item-count label is localized");
      Files_Suite.Support.Assert_Equal
        (Files.Localization.Text ("status.visible"),
         "visible",
         "visible-count label is localized");
      Files_Suite.Support.Assert_Equal
        (Files.Localization.Text ("status.selected"),
         "selected",
         "selected-count label is localized");
      Files_Suite.Support.Assert_Equal
        (Files.Localization.Text ("status.missing_metadata"),
         "Unavailable",
         "missing metadata fallback is localized");
      Files_Suite.Support.Assert_Equal
        (Files.Localization.Text ("accessibility.toolbar"),
         "Toolbar",
         "toolbar landmark is localized");
      Files_Suite.Support.Assert_Equal
        (Files.Localization.Text ("accessibility.main_view"),
         "Directory contents",
         "main-view landmark is localized");
      Files_Suite.Support.Assert_Equal
        (Files.Localization.Text ("accessibility.info_pane"),
         "Information pane",
         "info-pane landmark is localized");
      Files_Suite.Support.Assert_Equal
        (Files.Localization.Text ("accessibility.quick_look"),
         "Quick Look preview",
         "Quick Look landmark is localized");
      Assert
        (Files.Localization.Text ("quick_look.empty") /= "quick_look.empty",
         "Quick Look empty-preview message is localized");
      Assert
        (Files.Localization.Text ("quick_look.truncated") /= "quick_look.truncated",
         "Quick Look truncated-preview message is localized");
      Files_Suite.Support.Assert_Equal
        (Files.Localization.Text ("accessibility.root_selector"),
         "Root locations",
         "root-selector landmark is localized");
      Assert
        (Files.Localization.Text ("accessibility.favorite_toggle.on")
           /= "accessibility.favorite_toggle.on",
         "path-bar favorite-toggle on-state label is localized");
      Assert
        (Files.Localization.Text ("accessibility.favorite_toggle.off")
           /= "accessibility.favorite_toggle.off",
         "path-bar favorite-toggle off-state label is localized");
   end Test_Localization_Pane_Labels;
