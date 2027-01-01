with Files.Controller.Testing;
with Files.Operation_Results;
with Ada.Characters.Handling;
with Files.Items;
with Files.Model.Testing;
with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;
with I18N.Normalization;
with Ada.Directories;
with Ada.Strings;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;

with AUnit;
with AUnit.Assertions;
with AUnit.Test_Cases;

with Files.Application.Window_Policy;
with Files.Overlays.Command_Palette;
with Files.Model.Command_Palette;
with Files.Commands;
with Files.Controller;
with Files.File_System;
with Files.Localization;
with Files.Model;
with Files.Model.Selection;
with Files.Model.Rename;
with Files.Settings;
with Guikit.Command_Palette;
with Guikit.Input;
with Files.Types;
with Files.UI_Types;
with Guikit.Utf8.Editing;
with Files_Suite.Support;
with Files_Suite.Support.Disk;
with Files_Suite.Support.Models;

package body Files_Suite.Commands is

   use Ada.Strings.Unbounded;
   use AUnit.Assertions;
   use type Files.Operation_Results.Operation_Status;
   use type Guikit.Input.Key_Code;
   use type Guikit.Input.Modifier_Set;
   use Files_Suite.Support;
   use Files_Suite.Support.Models;
   use Files_Suite.Support.Disk;

   type Command_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Command_Test_Case) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Command_Test_Case);

   procedure Test_Clear_Filter_And_No_Command_Enablement (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Commands_Disabled_Without_Selection (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Pure_Command_Execution (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Command_Table_Complete (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Settings_Pane_Toggle_Commands (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Close_Command_Closes_Settings_Pane (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Settings_Field_Keys (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Settings_Pane_Modal_Blocking (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Recent_View_Command_Enablement (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Command_Identifiers_Registered (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Command_Modal_Allowlists (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Registered_Command_Metadata (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Command_Shortcut_Metadata (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Shortcut_Text_And_Search (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Palette_Folds_Every_Script (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Shortcut_Dispatch (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Selection_Command_Shortcuts (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Shortcut_Overrides (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Controller_Path_Input_Return (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Filter_Focus_And_Palette (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Filter_Input_Editing (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Filter_Input_Utf8_Cursor (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Filter_Word_Editing (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Arrow_Keys_Follow_Drawn_Text (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Utf8_Delete_At (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Filter_Word_Control_Separators (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Filter_Word_Unicode_Separators (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Filter_Return_And_Clear (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Range_Edges_And_Picker_Tree (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Multi_Rename_Multibyte_Edits (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Controller_Rename_Return (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Select_Matching_And_Rename_Many (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Connect_To_Server (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Open_As_Administrator_Offered (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Split_View_Commands (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Rename_Text_Selection (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Controller_Command_Palette_Escape_Priority (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Palette_Over_Rename_Returns_The_Keyboard (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Close_Command_Follows_Its_Binding (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Rebound_Close_Key_Reaches_Every_Owner (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Copy_Path_Command (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Window_Lifecycle_Entries (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Open_Containing_Folder_Command (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Compare_Two_Files (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Extract_Text (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Window_Tabs (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Save_Settings_Applies_Live (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Shift_Click_Range_Anchor (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Escape_Dismisses_Grid_Popups (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Sort_Menu_Keyboard (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Context_Menu_Keyboard (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Every_Context_Menu_Fits (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Tab_Focus_Ring (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Disabled_Command_Reasons (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Controller_Leaves_Completion_To_Caller (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding function Name (T : Command_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("files commands and controller");
   end Name;

   overriding procedure Register_Tests (T : in out Command_Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Clear_Filter_And_No_Command_Enablement'Access, "clear-filter enablement and the no-command no-op");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Palette_Folds_Every_Script'Access,
         "the palette folds case in every script, as the filter bar does");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Commands_Disabled_Without_Selection'Access,
         "commands without a selection or history are disabled and report why");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Pure_Command_Execution'Access, "pure command execution touches neither filesystem nor history");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Command_Table_Complete'Access,
         "every command has a unique identifier and a name key, and pure commands run through the one path");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Settings_Pane_Toggle_Commands'Access, "the settings pane toggles, seeds a draft, and resets");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Close_Command_Closes_Settings_Pane'Access, "the close command closes an open settings pane");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Settings_Field_Keys'Access, "settings fields keep the caret at the end and validate on Return");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Settings_Pane_Modal_Blocking'Access,
         "the settings pane opens by shortcut and blocks background commands");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Recent_View_Command_Enablement'Access,
         "the virtual recent view disables create, paste, rename, and search");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Command_Identifiers_Registered'Access, "command identifiers are registered");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Command_Modal_Allowlists'Access, "commands allowed while the root selector or settings pane is open");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Registered_Command_Metadata'Access,
         "every registered command has localized metadata and unique shortcuts");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Command_Shortcut_Metadata'Access, "command shortcut and persistence metadata");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Shortcut_Text_And_Search'Access, "shortcut text is normalized and search text includes aliases");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Shortcut_Dispatch'Access, "shortcuts dispatch through the command registry");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Selection_Command_Shortcuts'Access, "selection commands have their shortcuts");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Shortcut_Overrides'Access, "shortcut parsing, override resolution, and conflict lookup");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Controller_Path_Input_Return'Access, "controller commits path input on Return");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Filter_Focus_And_Palette'Access,
         "the filter shortcut focuses the filter and hands focus to the palette");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Filter_Input_Editing'Access, "filter input edits text at the cursor and updates the projection");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Filter_Input_Utf8_Cursor'Access,
         "the filter cursor moves and deletes whole UTF-8 characters and combining sequences");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Filter_Word_Editing'Access, "Control word movement and deletion in the filter input");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Arrow_Keys_Follow_Drawn_Text'Access,
         "the arrow keys move a caret through right-to-left text the way they point on the screen");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Utf8_Delete_At'Access,
         "text deletion at the caret handles edges, multibyte characters and words");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Filter_Word_Control_Separators'Access,
         "ASCII and C1 control characters separate words in the filter input");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Filter_Word_Unicode_Separators'Access,
         "Unicode spaces separate words and multibyte letters form whole words in the filter input");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Filter_Return_And_Clear'Access,
         "controller commits filter input on Return and clear-filter restores the listing");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Range_Edges_And_Picker_Tree'Access,
         "Shift+arrow stops at the listing's edges, and Copy To leaves an open folder tree open");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Multi_Rename_Multibyte_Edits'Access,
         "deleting in several rename rows at once keeps multibyte names whole");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Controller_Rename_Return'Access, "controller commits rename on Return");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Select_Matching_And_Rename_Many'Access,
         "a pattern selects the items it matches, and a rename of many numbers them or replaces text");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Connect_To_Server'Access,
         "Connect to Server reads an address, reaches it off the window's thread, opens it and keeps it");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Open_As_Administrator_Offered'Access,
         "Open as Administrator is offered for a folder, or the one shown, only where the host can ask");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Split_View_Commands'Access,
         "Split View asks the window for a second pane; Copy to Other Pane copies into that pane's folder");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Rename_Text_Selection'Access, "a rename field's text is selected by Ctrl+A and by dragging");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Controller_Command_Palette_Escape_Priority'Access, "controller prioritizes palette Escape");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Palette_Over_Rename_Returns_The_Keyboard'Access,
         "a palette opened over a rename hands the keyboard back, and Return then commits the rename");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Close_Command_Follows_Its_Binding'Access, "the close command follows its key binding");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Rebound_Close_Key_Reaches_Every_Owner'Access,
         "a close key rebound with a modifier reaches the tree and both paste dialogs");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Copy_Path_Command'Access, "copy-path joins selection paths for the system clipboard");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Window_Lifecycle_Entries'Access,
         "a window opened runs in the background, and an unsafe transport is said and redrawn");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Open_Containing_Folder_Command'Access, "open-containing-folder reveals a search result");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Compare_Two_Files'Access, "two selected files are compared, merged change by change and saved");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Extract_Text'Access, "all text of the selected files is extracted into one shown whole");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Window_Tabs'Access, "new windows and tabs are asked for, and the tab bar sits under the toolbar");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Save_Settings_Applies_Live'Access, "saving settings applies the view mode and sort to the live model");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Shift_Click_Range_Anchor'Access, "successive shift-clicks extend the range from a fixed anchor");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Escape_Dismisses_Grid_Popups'Access, "Escape dismisses grid popups instead of trapping the keyboard");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Sort_Menu_Keyboard'Access, "the sort menu navigates by arrows and applies on Enter");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Context_Menu_Keyboard'Access, "the context menu opens with Shift+F10 and navigates by arrows");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Every_Context_Menu_Fits'Access, "every context menu has room for its rows");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Tab_Focus_Ring'Access, "Tab and Shift+Tab cycle focus around grid, path input, and filter");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Disabled_Command_Reasons'Access,
         "a disabled command reports the reason its enablement rule gives");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Controller_Leaves_Completion_To_Caller'Access,
         "the controller answers a settings command or an overlay's Enter for its caller to complete");
   end Register_Tests;

   function Same_Shortcut
     (Left  : Files.Commands.Shortcut;
      Right : Files.Commands.Shortcut)
      return Boolean is
   begin
      return Left.Present
        and then Right.Present
        and then Left.Key = Right.Key
        and then Left.Modifiers = Right.Modifiers;
   end Same_Shortcut;

   procedure Test_Clear_Filter_And_No_Command_Enablement (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Commands_Disabled_Without_Selection (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Pure_Command_Execution (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Command_Table_Complete (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Settings_Pane_Toggle_Commands (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Close_Command_Closes_Settings_Pane (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Settings_Field_Keys (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Settings_Pane_Modal_Blocking (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Recent_View_Command_Enablement (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Command_Identifiers_Registered (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Command_Modal_Allowlists (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Registered_Command_Metadata (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Command_Shortcut_Metadata (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Shortcut_Text_And_Search (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Shortcut_Dispatch (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Selection_Command_Shortcuts (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Shortcut_Overrides (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Controller_Path_Input_Return (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Multi_Rename_Multibyte_Edits (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Range_Edges_And_Picker_Tree (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Filter_Focus_And_Palette (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Filter_Input_Editing (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Filter_Input_Utf8_Cursor (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Filter_Word_Editing (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Arrow_Keys_Follow_Drawn_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Utf8_Delete_At (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Filter_Word_Control_Separators (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Filter_Word_Unicode_Separators (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Filter_Return_And_Clear (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Controller_Rename_Return (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Select_Matching_And_Rename_Many (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Connect_To_Server (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Open_As_Administrator_Offered (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Split_View_Commands (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Rename_Text_Selection (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Controller_Command_Palette_Escape_Priority (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Palette_Over_Rename_Returns_The_Keyboard (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Close_Command_Follows_Its_Binding (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Rebound_Close_Key_Reaches_Every_Owner (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Copy_Path_Command (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Window_Lifecycle_Entries (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Open_Containing_Folder_Command (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Compare_Two_Files (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Extract_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Window_Tabs (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Shift_Click_Range_Anchor (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Escape_Dismisses_Grid_Popups (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Sort_Menu_Keyboard (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Tab_Focus_Ring (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Disabled_Command_Reasons (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Controller_Leaves_Completion_To_Caller (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Context_Menu_Keyboard (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Every_Context_Menu_Fits (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Save_Settings_Applies_Live (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Palette_Folds_Every_Script (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Command_Test_Case));
      return Result;
   end Suite;

end Files_Suite.Commands;
