with Files.Settings.Storage.Testing;
with Files.Settings.Drafts.Testing;
with Files.File_Types;
with Files.Settings.Drafts;
with Files.Settings.Storage;
with Files.Preference_Types;
with Files.Operation_Results;
with Files.Controller.Testing;
with Files.Settings.Open_Actions;
separate (Files_Suite.Settings)
   procedure Test_Settings_Draft_Apply_And_Save (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Loaded : constant Files.Settings.Settings_Parse_Result := Load_Saved_Details_Settings;
      Saved  : Files.Settings.Settings_Write_Result;

      --  What the settings pane's Save does with a draft: apply it, then
      --  write the result (Files.Controller.Testing.Save_Settings).
      function Save_Draft
        (Path     : String;
         Settings : Files.Settings.Settings_Model;
         Draft    : Files.Settings.Settings_Draft)
         return Files.Settings.Settings_Write_Result
      is
         Applied : constant Files.Settings.Settings_Parse_Result := Files.Settings.Drafts.Apply_Draft (Settings, Draft);
      begin
         if not Applied.Success then
            return (Success => False, Durable => False, Path => To_Unbounded_String (Path),
                    Error_Key => Applied.Error_Key);
         end if;
         return Files.Settings.Storage.Testing.Save_Text (Path, Files.Settings.To_Text (Applied.Settings));
      end Save_Draft;
   begin
      declare
         Reset_Draft : constant Files.Settings.Settings_Draft := Files.Settings.Drafts.Reset_Draft_To_Defaults;
      begin
         Files_Suite.Support.Assert_Equal
           (To_String (Reset_Draft.Scalars (Files.Settings.Default_View_Mode_Setting)),
            "small_icons",
            "reset settings draft restores default view mode");
      end;
      declare
         Draft_Path : constant String := Join (Join (Root, "draft-config"), "settings.conf");
         Draft      : Files.Settings.Settings_Draft := Files.Settings.Drafts.Make_Draft (Loaded.Settings);
         Draft_Load : Files.Settings.Settings_Parse_Result;
         Draft_Model : Files.Model.Window_Model := Sample_Model;
         Draft_Settings : constant Files.Settings.Settings_Model := Loaded.Settings;
         Controller_Result : Files.Controller.Controller_Result;
         Lookup : Files.Settings.Open_Actions.Action_Lookup_Result;
      begin
         --  With the pane closed, Save is disabled at the command entry.
         Controller_Result :=
           Files.Controller.Execute_Non_Settings_Command
             (Files.Commands.Save_Settings_Command, Draft_Model, Draft_Settings);
         Files_Suite.Support.Assert_Equal
           (Controller_Result.Operation.Status,
            Files.Operation_Results.Operation_Disabled,
            "closed settings pane cannot save settings");
         Files_Suite.Support.Assert_Equal
           (To_String (Controller_Result.Operation.Error_Key),
            "error.settings.closed",
            "closed settings save reports a localized disabled error");
         Draft.Scalars (Files.Settings.Default_View_Mode_Setting) := To_Unbounded_String ("details");
         Draft.Scalars (Files.Settings.Show_Hidden_Files_Setting) := To_Unbounded_String ("true");
         Draft.Scalars (Files.Settings.Sort_Field_Setting) := To_Unbounded_String ("size");
         Draft.Scalars (Files.Settings.Sort_Ascending_Setting) := To_Unbounded_String ("false");
         Draft.Scalars (Files.Settings.Theme_Setting) := To_Unbounded_String ("high_contrast");
         Draft.Scalars (Files.Settings.Icon_Theme_Setting) := To_Unbounded_String ("files-high-contrast");
         Draft.Scalars (Files.Settings.Font_Choice_Setting) := To_Unbounded_String ("/fonts/My Mono.ttf");
         Draft.Mappings (Files.Settings.Filetype_Mapping).Key := To_Unbounded_String ("log");
         Draft.Mappings (Files.Settings.Filetype_Mapping).Value := To_Unbounded_String ("text/x-log");
         Draft.Mappings (Files.Settings.Icon_Mapping).Key := To_Unbounded_String ("text/x-log");
         Draft.Mappings (Files.Settings.Icon_Mapping).Value := To_Unbounded_String ("text");
         Draft.Mappings (Files.Settings.Open_Action_Mapping).Key := To_Unbounded_String ("application/ld+json+alt");
         Draft.Mappings (Files.Settings.Open_Action_Mapping).Value := To_Unbounded_String ("json-editor {path}");
         Assert (Files.Settings.Drafts.Testing.Validate_Draft (Draft).Success,
           "settings draft validates editable values");
         Draft_Load := Files.Settings.Drafts.Apply_Draft (Loaded.Settings, Draft);
         Assert (Draft_Load.Success, "settings draft applies to a settings model");
         Files_Suite.Support.Assert_Equal
           (Draft_Load.Settings.Default_View,
            Files.Preference_Types.Details,
            "draft applies default view");
         Assert (Draft_Load.Settings.Show_Hidden_Files, "draft applies hidden-file flag");
         Files_Suite.Support.Assert_Equal
           (Draft_Load.Settings.Sort_Field_Value,
            Files.Types.Sort_Size,
            "draft applies sort field");
         Assert
           (Draft_Load.Settings.Theme = Files.Settings.Theme_High_Contrast,
            "draft applies the high-contrast theme");
         Files_Suite.Support.Assert_Equal
           (Files.Icon_Themes.Image (Draft_Load.Settings.Icon_Theme),
            "files-high-contrast",
            "draft applies icon theme selection");
         Files_Suite.Support.Assert_Equal
           (To_String (Draft_Load.Settings.Font_Path), "/fonts/My Mono.ttf", "draft applies the chosen font");
         declare
            Again : constant Files.Settings.Settings_Parse_Result :=
              Files.Settings.Parse (Files.Settings.To_Text (Draft_Load.Settings));
         begin
            Files_Suite.Support.Assert_Equal
              (To_String (Again.Settings.Font_Path), "/fonts/My Mono.ttf",
               "the chosen font, with its blank, is saved and read back");
            Assert (Length (Files.Settings.Parse (Files.Settings.To_Text (Loaded.Settings)).Settings.Font_Path) = 0,
                    "an automatic font is saved as none");
         end;
         Files_Suite.Support.Assert_Equal
           (Files.File_Types.Filetype_For_Extension (Draft_Load.Settings.Extension_Filetypes, "log"),
            "text/x-log",
            "draft applies filetype mapping");
         Files_Suite.Support.Assert_Equal
           (Files.File_Types.Icon_For_Filetype (Draft_Load.Settings.Icon_Mappings, "text/x-log"),
            "text",
            "draft applies icon mapping");
         Lookup :=
           Files.Settings.Open_Actions.Lookup_Open_Action
             (Draft_Load.Settings,
              "application/ld+json",
              [Guikit.Input.Alt_Key => True, others => False]);
         Assert (Lookup.Found, "draft applies modifier-specific open action");
         Files_Suite.Support.Assert_Equal
           (To_String (Lookup.Action.Executable),
            "json-editor",
            "draft action executable is parsed");
         Saved := Save_Draft (Draft_Path, Loaded.Settings, Draft);
         Assert (Saved.Success, "settings draft saves to disk");
         Draft_Load := Files.Settings.Storage.Load_File (Draft_Path);
         Assert (Draft_Load.Success, "saved draft settings load");
         Files_Suite.Support.Assert_Equal
           (Draft_Load.Settings.Default_View,
            Files.Preference_Types.Details,
            "saved draft persists default view");
         Files_Suite.Support.Assert_Equal
           (Files.File_Types.Filetype_For_Extension (Draft_Load.Settings.Extension_Filetypes, "log"),
            "text/x-log",
            "saved draft persists filetype mapping");
         Files_Suite.Support.Assert_Equal
           (Files.File_Types.Icon_For_Filetype (Draft_Load.Settings.Icon_Mappings, "text/x-log"),
            "text",
            "saved draft persists icon mapping");
         Lookup :=
           Files.Settings.Open_Actions.Lookup_Open_Action
             (Draft_Load.Settings,
              "application/ld+json",
              [Guikit.Input.Alt_Key => True, others => False]);
         Assert (Lookup.Found, "saved draft persists open action");
         Files_Suite.Support.Assert_Equal
           (To_String (Lookup.Action.Executable),
            "json-editor",
            "saved draft persists structured-suffix open action executable");
         Draft.Scalars (Files.Settings.Default_View_Mode_Setting) := To_Unbounded_String ("bad-view");
         Saved := Save_Draft (Draft_Path, Loaded.Settings, Draft);
         Assert (not Saved.Success, "invalid settings draft is not saved");
         Files_Suite.Support.Assert_Equal
           (To_String (Saved.Error_Key),
            "error.settings.invalid_view_mode",
            "invalid draft save reports validation diagnostic");
      end;
   end Test_Settings_Draft_Apply_And_Save;
