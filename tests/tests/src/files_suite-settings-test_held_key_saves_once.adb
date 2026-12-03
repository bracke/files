with Files.Interaction;
with Files.Overlays.Settings_Form;
with Files.Model.Jobs;
with Files_Suite.Listings;
with Files_Suite.Operations_Support;
separate (Files_Suite.Settings)
   --  A held arrow stepping a number in the settings pane: each repeat's
   --  step is in force at once, but the file is written (and the folder read
   --  again) once, when the key is let go -- not once per repeat. The window
   --  layer says which keys are repeats and saves once one is let go; here
   --  that is done by hand.
   procedure Test_Held_Key_Saves_Once (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Guikit.Settings_Panel.Field_Kind;
      Path     : constant String := Join (Root, "held.conf");
      Model    : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Result   : Files.Interaction.Interaction_Result;
      Found    : Boolean := False;

      function Written return Boolean is (Ada.Directories.Exists (Path));

      --  Opens the settings pane over Window and focuses its first number
      --  field.
      procedure Focus_Number (Window : in out Files.Model.Window_Model; In_Force : Files.Settings.Settings_Model) is
      begin
         Found := False;
         Files.Overlays.Settings_Form.Begin_Edit (Window, In_Force);
         Sections :
         for Section in 1 .. Files.Model.Settings_Pane.Section_Count (Window) loop
            Files.Model.Settings_Pane.Set_Active_Section (Window, Section);
            for Step in 1 .. 200 loop
               if Files.Model.Settings_Pane.Focused_Kind (Window) = Guikit.Settings_Panel.Number then
                  Found := True;
                  exit Sections;
               end if;
               Files.Model.Settings_Pane.Move_Focus (Window, 1);
            end loop;
         end loop Sections;
         Assert (Found, "the pane has a number field");
      end Focus_Number;
   begin
      Reset_Root;
      Focus_Number (Model, Settings);
      declare
         Key    : constant String := Files.Model.Settings_Pane.Focused_Key (Model);
         Before : constant String := Files.Model.Settings_Pane.Focused_Value (Model);
      begin
         Assert (not Written, "no settings file yet");
         --  Three repeats of a held Right.
         for Repeat in 1 .. 3 loop
            Files.Interaction.Handle_Key
              (Model, Settings, Path, Guikit.Input.Key_Right, Result => Result, Repeated => True);
         end loop;
         Assert (Files.Model.Settings_Pane.Focused_Value (Model) /= Before, Key & ": the held key stepped the value");
         Assert
           (not Files.Settings.Same_Content (Settings, Files.Settings.Default_Settings),
            Key & ": each step is in force at once");
         Assert (not Written, Key & ": nothing is written while the key is held");
         Assert (Files.Model.Held_Save_Is_Deferred (Model), "the save waits for the key's release");

         --  Let go: the window layer saves what was deferred, once.
         Files.Controller.Persist_Held_Settings (Model, Settings, Path);
         Assert (Written, Key & ": the value is written once the key is let go");
         declare
            Loaded : constant Files.Settings.Settings_Parse_Result := Files.Settings.Storage.Load_File (Path);
         begin
            Assert (Loaded.Success, "the written file loads");
            for Setting in Files.Settings.Scalar_Setting loop
               Files_Suite.Support.Assert_Equal
                 (Files.Settings.Testing.Scalar_Text (Loaded.Settings, Setting),
                  Files.Settings.Testing.Scalar_Text (Settings, Setting),
                  Key & ": the file holds the settings in force: " & Setting'Image);
            end loop;
         end;
         Assert (not Files.Model.Held_Save_Is_Deferred (Model), "nothing is left to save");
         Assert (Files.Settings.Same_Content (Files.Model.Settings_Pane.Saved_Of (Model), Settings),
                 Key & ": the pane counts what was written as saved");

         --  Held again while another process changes another setting in the
         --  file: the save takes that in, and the pane shows it and counts
         --  it as saved -- its next change is weighed against the file.
         for Repeat in 1 .. 2 loop
            Files.Interaction.Handle_Key
              (Model, Settings, Path, Guikit.Input.Key_Right, Result => Result, Repeated => True);
         end loop;
         declare
            Outside : Files.Settings.Settings_Model := Files.Settings.Storage.Load_File (Path).Settings;
            Stepped : constant String := Files.Model.Settings_Pane.Focused_Value (Model);
         begin
            Outside.Show_Hidden_Files := not Settings.Show_Hidden_Files;
            Write_File (Path, Files.Settings.To_Text (Outside));
            Files.Controller.Persist_Held_Settings (Model, Settings, Path);
            Assert (Settings.Show_Hidden_Files = Outside.Show_Hidden_Files,
                    Key & ": the other process's change is taken in");
            Assert (Files.Settings.Same_Content (Files.Model.Settings_Pane.Saved_Of (Model), Settings),
                    Key & ": the pane counts the merged settings as saved");
            Files_Suite.Support.Assert_Equal
              (Files.Model.Settings_Pane.Focused_Value (Model), Stepped, Key & ": and still shows the held steps");
            Files_Suite.Support.Assert_Equal
              (To_String
                 (Files.Model.Settings_Pane.Draft_Of (Model).Scalars (Files.Settings.Show_Hidden_Files_Setting)),
               Files.Settings.Testing.Scalar_Text (Settings, Files.Settings.Show_Hidden_Files_Setting),
               Key & ": the pane's draft shows the merged hidden-files setting");
         end;
      end;

      --  In a window showing a folder (background transfers on, as the GUI
      --  always runs): a held save that takes in another process's
      --  hidden-files change reads the folder again for it, in the
      --  background, and that read lands with the hidden file listed.
      declare
         Folder        : constant String := Join (Root, "held-folder");
         Hidden        : constant String := Join (Folder, ".held");
         Window_Path   : constant String := Join (Root, "held-window.conf");
         Window        : Files.Model.Window_Model;
         Window_Values : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      begin
         Ada.Directories.Create_Path (Folder);
         Write_File (Join (Folder, "plain.txt"));
         Write_File (Hidden);
         Write_File (Window_Path, Files.Settings.To_Text (Window_Values));
         declare
            Load : constant Files.File_System.Directory_Load_Result :=
              Files_Suite.Listings.Load_Directory (Folder, Window_Values);
         begin
            Files.Model.Initialize (Window, Folder, Load.Items, Folder);
         end;
         Files.Model.Jobs.Set_Background_Transfers (Window, True);
         Assert (Files.Model.Visible_Index_Of (Window, Hidden) = 0, "the hidden file starts unlisted");
         Focus_Number (Window, Window_Values);
         Files.Interaction.Handle_Key
           (Window, Window_Values, Window_Path, Guikit.Input.Key_Right, Result => Result, Repeated => True);
         Assert (Files.Model.Held_Save_Is_Deferred (Window), "the window's save waits for the key's release");
         declare
            Outside : Files.Settings.Settings_Model := Files.Settings.Storage.Load_File (Window_Path).Settings;
         begin
            Outside.Show_Hidden_Files := True;
            Write_File (Window_Path, Files.Settings.To_Text (Outside));
         end;
         Files.Controller.Persist_Held_Settings (Window, Window_Values, Window_Path);
         Assert (Window_Values.Show_Hidden_Files, "the window takes the other process's change in");
         Files_Suite.Operations_Support.Await_Scheduled_Read
           (Window, Window_Values, "the held save reads the folder again for the hidden-files change");
         Assert (Files.Model.Visible_Index_Of (Window, Hidden) /= 0,
                 "the read lands and the hidden file is listed");
      end;
   end Test_Held_Key_Saves_Once;
