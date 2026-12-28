with Files.Interaction.Testing;
with Files.Preference_Types;
with Files_Suite.Support.Models;
with Guikit.Input;
separate (Files_Suite.Interaction)
   procedure Test_Column_And_Group_Commands (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Preference_Types.Group_Mode;
      Model    : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Result   : Files.Interaction.Interaction_Result;
      Before   : constant Boolean :=
        Settings.Column_Visible (Files.Preference_Types.Permissions_Column);
   begin
      --  The toggle command flips the persisted visibility and reports the
      --  settings change through the interaction result.
      Files.Interaction.Testing.Execute_Command
        (Model             => Model,
         Settings          => Settings,
         Settings_Path     => "",
         Command           => Files.Commands.Toggle_Column_Permissions_Command,
         Result            => Result);
      Assert (Settings.Column_Visible (Files.Preference_Types.Permissions_Column) /= Before,
              "the permissions-column command flips its visibility");
      Assert (Result.Settings_Changed, "the column toggle reports a settings change");

      --  Run again through the same entry, the settings command flips back.
      Files.Interaction.Testing.Execute_Command
        (Model             => Model,
         Settings          => Settings,
         Settings_Path     => "",
         Command           => Files.Commands.Toggle_Column_Permissions_Command,
         Result            => Result);
      Files_Suite.Support.Assert_Equal
        (Settings.Column_Visible (Files.Preference_Types.Permissions_Column),
         Before,
         "the interaction layer applies the settings command once per call");

      --  The group command advances the persisted grouping mode.
      Result.Clear_Pending_Text := True;
      Files.Interaction.Testing.Execute_Command
        (Model             => Model,
         Settings          => Settings,
         Settings_Path     => "",
         Command           => Files.Commands.Cycle_Group_By_Command,
         Result            => Result);
      Files_Suite.Support.Assert_Equal
        (Settings.Group_By,
         Files.Preference_Types.Group_By_Type,
         "the group-by command advances the grouping mode");
      Assert
        (not Result.Clear_Pending_Text,
         "direct command execution clears unrelated follow-up flags (clear pending text)");

      --  F7 cycles the colour theme, as in the PDF viewer, and no other command
      --  has the key: dark, light, high contrast, then dark again, each saved.
      declare
         use type Files.Settings.Theme_Choice;
         use type Guikit.Input.Key_Code;
         Key : constant Files.Commands.Shortcut := Files.Commands.Shortcut_For (Files.Commands.Cycle_Theme_Command);
         Expected : constant array (1 .. 3) of Files.Settings.Theme_Choice :=
           [Files.Settings.Theme_Light, Files.Settings.Theme_High_Contrast, Files.Settings.Theme_Dark];
      begin
         Assert (Key.Present and then Key.Key = Guikit.Input.Key_F7, "the theme command is on F7");
         for Id in Files.Commands.Command_Id loop
            Assert (Id = Files.Commands.Cycle_Theme_Command
                    or else not Files.Commands.Shortcut_For (Id).Present
                    or else Files.Commands.Shortcut_For (Id).Key /= Guikit.Input.Key_F7,
                    "F7 belongs to the theme command alone");
         end loop;
         Assert (Settings.Theme = Files.Settings.Theme_Dark, "dark to begin with");
         for Theme of Expected loop
            Files.Interaction.Testing.Execute_Command
              (Model         => Model,
               Settings      => Settings,
               Settings_Path => "",
               Command       => Files.Commands.Cycle_Theme_Command,
               Result        => Result);
            Assert (Settings.Theme = Theme and then Result.Settings_Changed,
                    "the theme command moves to " & Theme'Image);
         end loop;
      end;

      --  With grouping active in the details view, Build_Snapshot inserts a
      --  non-selectable header row (Visible_Index zero) ahead of the items.
      Files.Model.Set_View_Mode (Model, Files.Preference_Types.Details);
      declare
         Snapshot : constant Files.Rendering.View_Snapshot :=
           Files.Rendering.Build_Snapshot (Model, Settings);
         Header_Rows : Natural := 0;
         Item_Rows   : Natural := 0;
      begin
         for Item of Snapshot.Items loop
            if Item.Is_Group_Header then
               Header_Rows := Header_Rows + 1;
               Files_Suite.Support.Assert_Equal (Item.Visible_Index, 0, "a group header carries no visible index");
            else
               Item_Rows := Item_Rows + 1;
               Assert (Item.Visible_Index > 0, "a real row keeps its visible index");
            end if;
         end loop;
         Assert (Header_Rows >= 1, "grouping inserts at least one header row");
         Files_Suite.Support.Assert_Equal (Item_Rows, 3, "every sample item survives grouping");
      end;
   end Test_Column_And_Group_Commands;
