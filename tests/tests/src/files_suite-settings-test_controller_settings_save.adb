with Files.File_Types;
with Files.Settings.Storage;
with Files.Preference_Types;
with Files.Overlays.Settings_Form;
with Files.Operation_Results;
with Files.Controller.Testing;
with Files.Model.Settings_Pane;
with Files.Settings.Open_Actions;
separate (Files_Suite.Settings)
   procedure Test_Controller_Settings_Save (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Loaded : constant Files.Settings.Settings_Parse_Result := Load_Saved_Details_Settings;
   begin
      Ada.Directories.Create_Path (Join (Root, "settings-dir"));
      declare
         Draft_Path : constant String := Join (Join (Root, "draft-config"), "settings.conf");
         Draft_Load : Files.Settings.Settings_Parse_Result;
         Draft_Model : Files.Model.Window_Model := Sample_Model;
         Draft_Settings : Files.Settings.Settings_Model := Loaded.Settings;
         Controller_Result : Files.Controller.Controller_Result;
         Lookup : Files.Settings.Open_Actions.Action_Lookup_Result;
         Ctrl : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers;
      begin
         Ctrl (Guikit.Input.Control_Key) := True;
         --  The earlier draft save left a settings file at Draft_Path; saves
         --  replace it atomically, so only its presence matters here.
         Ada.Directories.Create_Path (Join (Root, "draft-config"));
         Write_File (Draft_Path, "[settings]" & ASCII.LF & "default_view_mode = details" & ASCII.LF);
         Files.Overlays.Settings_Form.Begin_Edit (Draft_Model, Draft_Settings);
         --  Parse no longer injects the built-in mappings (the file is now
         --  authoritative), so seed this draft-editing test's mapping set from
         --  the defaults directly, keeping the same populated set it relies on.
         declare
            Defaults : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
         begin
            Draft_Settings.Extension_Filetypes := Defaults.Extension_Filetypes;
            Draft_Settings.Icon_Mappings := Defaults.Icon_Mappings;
            Draft_Settings.Open_Actions := Defaults.Open_Actions;
         end;
         Files.Model.Settings_Pane.Close (Draft_Model);
         Files_Suite.Support.Discard (
           Files.Controller.Execute_Non_Settings_Command
             (Files.Commands.Toggle_Settings_Pane_Command, Draft_Model, Draft_Settings));
         Files_Suite.Support.Assert_Equal
           (Files.Model.Focus (Draft_Model),
            Files.UI_Types.Focus_Settings_Input,
            "controller settings command opens editable settings focus");
         Files_Suite.Support.Discard
           (Files.Controller.Testing.Handle_Key (Draft_Model, Draft_Settings, Guikit.Input.Key_Right));
         Files.Controller.Testing.Replace_Focused_Text (Draft_Model, "details");
         Files_Suite.Support.Discard
           (Files.Controller.Testing.Handle_Key (Draft_Model, Draft_Settings, Guikit.Input.Key_Down));
         Files.Controller.Testing.Replace_Focused_Text (Draft_Model, "true");
         Files.Controller.Testing.Replace_Focused_Text (Draft_Model, "high_contrast");
         Files.Controller.Testing.Replace_Focused_Text (Draft_Model, "files-high-contrast");
         Files_Suite.Support.Discard (
           Files.Controller.Testing.Handle_Key (Draft_Model, Draft_Settings, Guikit.Input.Key_N, Ctrl));
         Files.Controller.Testing.Replace_Focused_Text (Draft_Model, "tmpdel");
         Files.Controller.Testing.Replace_Focused_Text (Draft_Model, "text/x-delete-me");
         Files_Suite.Support.Discard (
           Files.Controller.Testing.Handle_Key (Draft_Model, Draft_Settings, Guikit.Input.Key_Delete, Ctrl));
         Files.Controller.Testing.Replace_Focused_Text (Draft_Model, "cfg");
         Files.Controller.Testing.Replace_Focused_Text (Draft_Model, "text/x-config");
         Files.Controller.Testing.Replace_Focused_Text (Draft_Model, "text/x-config");
         Files.Controller.Testing.Replace_Focused_Text (Draft_Model, "text");
         Files.Controller.Testing.Replace_Focused_Text (Draft_Model, "text/markdown");
         Files.Controller.Testing.Replace_Focused_Text (Draft_Model, "reader {path}");
         declare
            Bad : Files.Settings.Settings_Draft := Files.Model.Settings_Pane.Draft_Of (Draft_Model);
         begin
            Bad.Scalars (Files.Settings.Default_View_Mode_Setting) := To_Unbounded_String ("bad-view");
            Files.Overlays.Settings_Form.Set_Draft (Draft_Model, Bad);
         end;
         Controller_Result := Files.Controller.Testing.Save_Settings (Draft_Model, Draft_Settings, Draft_Path);
         Files_Suite.Support.Assert_Equal
           (Controller_Result.Operation.Status,
            Files.Operation_Results.Operation_Failed,
            "controller rejects invalid settings draft");
         Files_Suite.Support.Assert_Equal
           (To_String (Controller_Result.Operation.Error_Key),
            "error.settings.invalid_view_mode",
            "controller invalid settings save reports validation error");
         Files_Suite.Support.Assert_Equal
           (To_String (Controller_Result.Operation.Path),
            Draft_Path,
            "controller invalid settings save reports settings path");
         declare
            Good : Files.Settings.Settings_Draft := Files.Model.Settings_Pane.Draft_Of (Draft_Model);
         begin
            Good.Scalars (Files.Settings.Default_View_Mode_Setting) := To_Unbounded_String ("details");
            Good.Scalars (Files.Settings.Theme_Setting) := To_Unbounded_String ("high_contrast");
            Good.Scalars (Files.Settings.Icon_Theme_Setting) := To_Unbounded_String ("files-high-contrast");
            Good.Scalars (Files.Settings.Show_Hidden_Files_Setting) := To_Unbounded_String ("true");
            Good.Mappings (Files.Settings.Filetype_Mapping).Keys.Clear;
            Good.Mappings (Files.Settings.Filetype_Mapping).Values.Clear;
            Good.Mappings (Files.Settings.Filetype_Mapping).Keys.Append (To_Unbounded_String ("cfg"));
            Good.Mappings (Files.Settings.Filetype_Mapping).Values.Append (To_Unbounded_String ("text/x-config"));
            Good.Mappings (Files.Settings.Filetype_Mapping).Keys.Append (To_Unbounded_String ("txt"));
            Good.Mappings (Files.Settings.Filetype_Mapping).Values.Append (To_Unbounded_String ("text/plain"));
            Good.Mappings (Files.Settings.Icon_Mapping).Keys.Clear;
            Good.Mappings (Files.Settings.Icon_Mapping).Values.Clear;
            Good.Mappings (Files.Settings.Icon_Mapping).Keys.Append (To_Unbounded_String ("text/x-config"));
            Good.Mappings (Files.Settings.Icon_Mapping).Values.Append (To_Unbounded_String ("text"));
            Good.Mappings (Files.Settings.Open_Action_Mapping).Keys.Clear;
            Good.Mappings (Files.Settings.Open_Action_Mapping).Values.Clear;
            Good.Mappings (Files.Settings.Open_Action_Mapping).Keys.Append (To_Unbounded_String ("text/markdown"));
            Good.Mappings (Files.Settings.Open_Action_Mapping).Values.Append (To_Unbounded_String ("reader {path}"));
            Files.Overlays.Settings_Form.Set_Draft (Draft_Model, Good);
         end;
         Controller_Result :=
           Files.Controller.Testing.Save_Settings (Draft_Model, Draft_Settings, Join (Root, "settings-dir"));
         Files_Suite.Support.Assert_Equal
           (Controller_Result.Operation.Status,
            Files.Operation_Results.Operation_Failed,
            "controller settings save rejects directory path");
         Files_Suite.Support.Assert_Equal
           (To_String (Controller_Result.Operation.Error_Key),
            "error.settings.not_file",
            "controller settings save directory failure reports not-file diagnostic");
         Files_Suite.Support.Assert_Equal
           (Draft_Settings.Default_View,
            Loaded.Settings.Default_View,
            "controller settings save failure preserves live settings");
         Controller_Result := Files.Controller.Testing.Save_Settings (Draft_Model, Draft_Settings, Draft_Path);
         Files_Suite.Support.Assert_Equal
           (Controller_Result.Operation.Status,
            Files.Operation_Results.Operation_Success,
            "controller saves edited settings draft");
         Files_Suite.Support.Assert_Equal
           (Draft_Settings.Default_View,
            Files.Preference_Types.Details,
            "controller save updates live settings");
         Assert
           (Draft_Settings.Theme = Files.Settings.Theme_High_Contrast,
            "controller save updates the live theme setting");
         Files_Suite.Support.Assert_Equal
           (Files.Icon_Themes.Image (Draft_Settings.Icon_Theme),
            "files-high-contrast",
            "controller save updates live icon theme");
         Files_Suite.Support.Assert_Equal
           (Files.File_Types.Filetype_For_Extension (Draft_Settings.Extension_Filetypes, "cfg"),
            "text/x-config",
            "controller save updates live filetype mappings");
         Files_Suite.Support.Assert_Equal
           (Files.File_Types.Filetype_For_Extension (Draft_Settings.Extension_Filetypes, "txt"),
            "text/plain",
            "controller save preserves other filetype mappings");
         Files_Suite.Support.Assert_Equal
           (Files.File_Types.Filetype_For_Extension (Draft_Settings.Extension_Filetypes, "tmpdel"),
            "",
            "controller save omits removed filetype mappings");
         Files_Suite.Support.Assert_Equal
           (Files.File_Types.Icon_For_Filetype (Draft_Settings.Icon_Mappings, "text/x-config"),
            "text",
            "controller save updates live icon mappings");
         Lookup :=
           Files.Settings.Open_Actions.Lookup_Open_Action
             (Draft_Settings,
              "text/markdown",
              Guikit.Input.No_Modifiers);
         Assert (Lookup.Found, "controller save updates live open-action settings");
         Draft_Load := Files.Settings.Storage.Load_File (Draft_Path);
         Assert (Draft_Load.Success, "controller-saved settings file reloads");
         Assert (Draft_Load.Settings.Show_Hidden_Files, "controller save persists edited hidden-file flag");
         declare
            Missing_Current_Path : constant String := Join (Root, "settings-save-missing-current");
            Missing_Model        : Files.Model.Window_Model;
            Missing_Settings     : Files.Settings.Settings_Model := Draft_Settings;
            Missing_Items        : Files.Items.Item_Vectors.Vector;
            Missing_Result       : Files.Controller.Controller_Result;
         begin
            Ada.Directories.Create_Path (Missing_Current_Path);
            Files.Model.Initialize
              (Missing_Model,
               Directory_Path    => Missing_Current_Path,
               Items             => Missing_Items,
               Home_Path         => "/home/test",
               Default_View_Mode => Files.Preference_Types.Small_Icons);
            Missing_Result :=
              Files.Controller.Execute_Non_Settings_Command
                (Files.Commands.Toggle_Settings_Pane_Command, Missing_Model, Missing_Settings);
            Files_Suite.Support.Assert_Equal
              (Missing_Result.Status,
               Files.Controller.Controller_Command_Executed,
               "missing-current save fixture executes settings command");
            Assert
              (Files.Model.Settings_Pane.Is_Open (Missing_Model),
               "missing-current save fixture opens settings pane");
            Ada.Directories.Delete_Directory (Missing_Current_Path);
            --  A save reads the folder again only for what changes the
            --  listing: here the hidden filter.
            declare
               Hiding : Files.Settings.Settings_Draft := Files.Model.Settings_Pane.Draft_Of (Missing_Model);
            begin
               Hiding.Scalars (Files.Settings.Show_Hidden_Files_Setting) :=
                 To_Unbounded_String (if Missing_Settings.Show_Hidden_Files then "false" else "true");
               Files.Overlays.Settings_Form.Set_Draft (Missing_Model, Hiding);
            end;
            Missing_Result := Files.Controller.Testing.Save_Settings (Missing_Model, Missing_Settings, Draft_Path);
            Files_Suite.Support.Assert_Equal
              (Missing_Result.Operation.Status,
               Files.Operation_Results.Operation_Failed,
               "controller settings save reports post-save refresh failure");
            Assert
              (To_String (Missing_Result.Operation.Error_Key) /= "",
               "controller settings save keeps refresh failure diagnostic");
            Files_Suite.Support.Assert_Equal
              (Files.Model.Last_Error_Key (Missing_Model),
               To_String (Missing_Result.Operation.Error_Key),
               "controller settings save leaves refresh failure visible");
         end;
      end;
   end Test_Controller_Settings_Save;
