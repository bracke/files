with Files.Filter_Terms;
with Files.Settings.Path_References;
with Files.Settings.Saved_Searches;
with Files.Settings.Storage.Testing;
separate (Files_Suite.Settings)
   --  A saved search keeps everything it asks for through the settings file,
   --  its separators and quotes included; an entry that is none is skipped;
   --  two processes' searches merge by name; a moved folder is followed.
   procedure Test_Saved_Searches_Persist (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Settings.Saved_Search_Vectors.Vector;
      package Terms renames Files.Filter_Terms;
      package Saved renames Files.Settings.Saved_Searches;

      function Search (Name, Folder, Words : String; Choice : Terms.Choices := (others => <>))
                       return Files.Settings.Saved_Search is
        (Name   => To_Unbounded_String (Name),
         Folder => To_Unbounded_String (Folder),
         Words  => To_Unbounded_String (Words),
         Choice => Choice,
         others => <>);

      Videos : constant Files.Settings.Saved_Search :=
        Search ("Große | 100%7C ""Videos""", Join (Root, "a|b%25"), "x|y ""two words"" \d%",
                (Place => Terms.Search_Place'Last, In_Contents => True, Kind => Terms.Item_Type'Last,
                 Age => Terms.Age_Choice'Last, Size => Terms.Size_Choice'Last, Pattern => True));
      Newest : constant Files.Settings.Saved_Search :=
        (Search ("Newest", Join (Root, "plain"), "w") with delta
           Sorted => True, Sort => Files.Types.Sort_Changed, Ascending => False);
      Plain  : constant Files.Settings.Saved_Search := Search ("Plain", Join (Root, "plain"), "");
      Base, Mine, Theirs : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
   begin
      Assert (Ada.Strings.Fixed.Index (Files.Settings.To_Text (Base), "[searches]") = 0,
              "a file with no saved search has no section an earlier version refuses");
      Saved.Save (Base, Videos);
      Saved.Save (Base, Plain);
      Saved.Save (Base, Newest);
      declare
         Read : constant Files.Settings.Settings_Parse_Result :=
           Files.Settings.Parse (Files.Settings.To_Text (Base));
      begin
         Assert (Read.Success, "the file is read back");
         Assert (Read.Settings.Searches = Base.Searches,
                 "with the searches as they were saved, how one is sorted included");
      end;
      Saved.Remove (Base, "Newest");

      declare
         LF   : constant String := [1 => ASCII.LF];
         Good : constant String := "search = ""N|/f|w|this_folder|names|any_type|any_time|any_size|words""" & LF;
         Read : constant Files.Settings.Settings_Parse_Result :=
           Files.Settings.Parse
             ("[searches]" & LF & Good & Good
              & "search = ""Unknown|/f|w|this_folder|names|any_type|any_time|huge|words""" & LF
              & "search = ""Short|/f|w""" & LF
              & "search = ""Sort|/f|w|this_folder|names|any_type|any_time|any_size|words|colour|ascending""" & LF
              & "search = ""Half|/f|w|this_folder|names|any_type|any_time|any_size|words|size""" & LF
              & "search = ""|/f|w|this_folder|names|any_type|any_time|any_size|words""" & LF
              & "search = """"" & LF);
      begin
         Assert (Read.Success, "entries that are no search do not reject the file");
         Files_Suite.Support.Assert_Equal
           (Natural (Read.Settings.Searches.Length), 1, "they are skipped, and so is a name's second");
         Assert (not Read.Settings.Searches (1).Sorted, "one saved before sorts were kept says none");
      end;

      --  Names are kept apart, and what cannot be stored is not kept.
      Saved.Rename (Base, "Plain", To_String (Videos.Name));
      Assert (Saved.Index_Of (Base, "Plain") = 2, "a search is not given a name another has");
      Saved.Rename (Base, "Plain", "Other");
      Assert (Saved.Index_Of (Base, "Other") = 2 and then Saved.Index_Of (Base, "Plain") = 0, "renamed in its place");
      Saved.Save (Base, Search ("Bad" & ASCII.LF, Root, "w"));
      Saved.Save (Base, Search (" ", Root, "w"));
      Files_Suite.Support.Assert_Equal (Natural (Base.Searches.Length), 2, "nor is one kept that no file can hold");
      Saved.Save (Base, Search ("Other", Root, "changed"));
      Assert (Natural (Base.Searches.Length) = 2 and then To_String (Base.Searches (2).Words) = "changed",
              "saved again under its name, it is replaced");

      Mine := Base;
      Theirs := Base;
      Saved.Save (Mine, Search ("Mine", Root, "m"));
      Saved.Remove (Mine, "Other");
      Saved.Save (Theirs, Search ("Theirs", Root, "t"));
      declare
         Merged : constant Files.Settings.Settings_Model :=
           Files.Settings.Storage.Testing.Merged_Settings (Base, Mine, Theirs);
      begin
         Assert (Saved.Index_Of (Merged, "Mine") > 0 and then Saved.Index_Of (Merged, "Theirs") > 0
                 and then Saved.Index_Of (Merged, "Other") = 0
                 and then Saved.Index_Of (Merged, To_String (Videos.Name)) > 0,
                 "both processes' changes are kept");
      end;

      --  A moved folder is followed, one that was removed is not forgotten.
      declare
         Moves   : Files.Types.Path_Move_Vectors.Vector;
         Changed : Boolean;
      begin
         Saved.Save (Base, Search ("Inside", Join (Join (Root, "old"), "deep"), "w"));
         Moves.Append
           (Files.Types.Path_Move'(From => To_Unbounded_String (Join (Root, "old")),
                                    To   => To_Unbounded_String (Join (Root, "new")),
                                    Kind => Files.Types.Moved));
         Files.Settings.Path_References.Follow_Path_Moves (Base, Moves, Changed);
         Assert (Changed and then To_String (Base.Searches (3).Folder) = Join (Join (Root, "new"), "deep"),
                 "a search follows the folder it is for");
         Moves.Clear;
         Moves.Append
           (Files.Types.Path_Move'(From => To_Unbounded_String (Join (Root, "new")), To => <>,
                                    Kind => Files.Types.Removed));
         Files.Settings.Path_References.Follow_Path_Moves (Base, Moves, Changed);
         Assert (not Changed and then Saved.Index_Of (Base, "Inside") = 3, "one whose folder is gone is kept");
      end;
   end Test_Saved_Searches_Persist;
