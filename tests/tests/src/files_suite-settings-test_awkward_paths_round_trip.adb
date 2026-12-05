with Files.Settings.Path_References;
with Files.Settings.Storage.Testing;
with Files.Settings.Path_References.Testing;
separate (Files_Suite.Settings)
   --  Favorites, recent items and labels whose paths hold what the settings
   --  format quotes or splits on -- a double quote, a bar (a label splits at
   --  its first), a hash, an equals sign, leading and trailing blanks,
   --  backslashes and non-ASCII text -- come back as they went out: through
   --  the text (To_Text, then Parse), the text as Notepad saves it (a BOM,
   --  CRLF line ends), and the file (Write, then Load_File).
   procedure Test_Awkward_Paths_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Preference_Types.Color_Label;
      use type Files.Types.String_Vectors.Vector;
      Root   : constant String := Files_Suite.Support.Disk.Root;
      Leaves : constant array (Positive range <>) of Unbounded_String :=
        [To_Unbounded_String ("say ""cheese"""),
         To_Unbounded_String ("pipe|bar|twice"),
         To_Unbounded_String ("hash #1 # not a comment"),
         To_Unbounded_String ("key = value"),
         To_Unbounded_String ("  leading blanks"),
         To_Unbounded_String ("trailing blanks  "),
         To_Unbounded_String ("back\slash\Users\x y"),
         To_Unbounded_String ("na" & Character'Val (16#C3#) & Character'Val (16#AF#) & "ve "
                              & Character'Val (16#E6#) & Character'Val (16#97#) & Character'Val (16#A5#))];
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Paths    : Files.Types.String_Vectors.Vector;
      Path     : constant String := Files_Suite.Support.Disk.Join (Root, "awkward-paths.conf");

      Real_Count : constant Positive :=
        Files.Preference_Types.Real_Color_Label'Pos (Files.Preference_Types.Real_Color_Label'Last)
        - Files.Preference_Types.Real_Color_Label'Pos (Files.Preference_Types.Real_Color_Label'First) + 1;

      function Label_For (Index : Positive) return Files.Preference_Types.Color_Label is
        (Files.Preference_Types.Color_Label'Val
           (Files.Preference_Types.Color_Label'Pos (Files.Preference_Types.Real_Color_Label'First)
            + (Index - 1) mod Real_Count));

      procedure Check (Loaded : Files.Settings.Settings_Parse_Result; Context : String) is
      begin
         Assert (Loaded.Success, Context & ": the settings load");
         Assert (Files.Settings.Path_References.Favorite_Paths (Loaded.Settings) = Paths,
                 Context & ": every favorite comes back as it was, in order");
         Assert (Files.Settings.Path_References.Recent_Paths (Loaded.Settings)
                 = Files.Settings.Path_References.Recent_Paths (Settings),
                 Context & ": every recent item comes back as it was, in order");
         for Index in Paths.First_Index .. Paths.Last_Index loop
            Assert (Files.Settings.Path_References.Testing.Label_Of (Loaded.Settings, To_String (Paths (Index)))
                    = Label_For (Index),
                    Context & ": the label of " & To_String (Paths (Index)) & " comes back");
         end loop;
      end Check;
   begin
      Files_Suite.Support.Disk.Reset_Root;
      for Index in Leaves'Range loop
         declare
            Full : constant String := Files_Suite.Support.Disk.Join (Root, To_String (Leaves (Index)));
         begin
            Paths.Append (To_Unbounded_String (Full));
            Files.Settings.Path_References.Testing.Add_Favorite (Settings, Full);
            Files.Settings.Path_References.Note_Recent (Settings, Full);
            Files.Settings.Path_References.Testing.Set_Label (Settings, Full, Label_For (Index));
         end;
      end loop;
      Assert (Files.Settings.Path_References.Favorite_Paths (Settings) = Paths,
              "every path is a favorite to begin with");
      Files_Suite.Support.Assert_Equal
        (Natural (Files.Settings.Path_References.Recent_Paths (Settings).Length), Natural (Paths.Length),
         "and recent");

      declare
         Text : constant String := Files.Settings.To_Text (Settings);
         CRLF_Text : Unbounded_String :=
           To_Unbounded_String (Character'Val (16#EF#) & Character'Val (16#BB#) & Character'Val (16#BF#));
      begin
         Check (Files.Settings.Parse (Text), "through the text");
         for Ch of Text loop
            if Ch = ASCII.LF then
               Append (CRLF_Text, ASCII.CR & ASCII.LF);
            else
               Append (CRLF_Text, Ch);
            end if;
         end loop;
         Check (Files.Settings.Parse (To_String (CRLF_Text)), "through the text with a BOM and CRLF");
      end;

      declare
         Written : constant Files.Settings.Settings_Write_Result :=
           Files.Settings.Storage.Testing.Write (Path, Settings);
      begin
         Assert (Written.Success, "the settings are written");
         Check (Files.Settings.Storage.Load_File (Path), "through the file");
      end;
      Files_Suite.Support.Disk.Reset_Root;
   end Test_Awkward_Paths_Round_Trip;
