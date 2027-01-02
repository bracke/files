with Files.Settings.Own_Commands;
with Files.Overlays.Command_Palette;
with Files.Text_Case;
with Files.Input_Actions;
with Files.Interaction;
with Files.Model.Command_Palette;
with Files.Model.Filtering;
with Files.Model.Selection;

with Files.Refresh.Testing;
with Files.Settings.Path_References.Testing;
with Files.UI_Types;
with Files_Suite.Listings;
with Files_Suite.Support.Disk;
separate (Files_Suite.Settings)
   --  Notes, and the user's own commands: the settings file brings both back
   --  as they were written; a note stays when its item's label goes, and goes
   --  by itself; note: finds an item in a folder and in a search; the note's
   --  and the commands' prompts keep, run and forget what was typed.
   procedure Test_Notes_And_Own_Commands (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Model.Prompt_Kind;
      use type Files.Preference_Types.Color_Label;
      package Disk renames Files_Suite.Support.Disk;
      package Paths renames Files.Settings.Path_References;
      Dir      : constant String := Disk.Join (Disk.Root, "notes");
      Path     : constant String := Disk.Join (Disk.Root, "notes.conf");
      One      : constant String := Disk.Join (Dir, "one.txt");
      Written  : constant String := "50% | #Holiday ""in"" Rome";
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model    : Files.Model.Window_Model;
      Result   : Files.Interaction.Interaction_Result;

      function Note_Of (From : Files.Settings.Settings_Model; Item : String) return String is
        (Paths.Note_Of (Paths.Index_Paths (From, Files.Text_Case.Ask_Each_Path), Item));

      function Read_Back return Files.Settings.Settings_Model is
         Parsed : constant Files.Settings.Settings_Parse_Result :=
           Files.Settings.Parse (Files.Settings.To_Text (Settings));
      begin
         Assert (Parsed.Success, "the settings are read back");
         return Parsed.Settings;
      end Read_Back;

      procedure Run (Command : Files.Commands.Command_Id) is
      begin
         Files.Interaction.Apply_Input_Action
           (Model, Settings, Path, (Kind => Files.Input_Actions.Command_Input_Action, Command => Command),
            Guikit.Input.No_Modifiers, Result);
      end Run;

      --  Type Text into the open prompt and press Enter.
      procedure Answer (Text : String) is
      begin
         Files.Model.Command_Palette.Set_Query (Model, Text);
         Files.Overlays.Command_Palette.Ensure_Listed (Model);
         Files.Interaction.Handle_Key (Model, Settings, Path, Guikit.Input.Key_Return, Result => Result);
      end Answer;
   begin
      Disk.Reset_Root;
      Ada.Directories.Create_Path (Dir);
      Disk.Write_File (One, "1");
      Disk.Write_File (Disk.Join (Dir, "two.txt"), "2");
      Files.Model.Initialize (Model, Dir, Files_Suite.Listings.Load_Directory (Dir, Settings).Items, Dir);
      Assert (Files.Model.Selection.Select_By_Path (Model, One), "the item is selected");

      Run (Files.Commands.Edit_Note_Command);
      Assert (Files.Model.Command_Palette.Prompt_Of (Model) = Files.Model.Prompt_Note, "a note is asked for");
      Answer (Written);
      Files_Suite.Support.Assert_Equal (Note_Of (Settings, One), Written, "the note typed is kept");
      Files_Suite.Support.Assert_Equal (Note_Of (Read_Back, One), Written, "the file brings the note back");
      Run (Files.Commands.Edit_Note_Command);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Command_Palette.Query (Model), Written, "the note there is is typed in");
      Files.Model.Command_Palette.Close (Model);

      Files.Model.Filtering.Set_Filter (Model, "note:#holiday");
      Files.Controller.Sync_Grouping (Model, Settings);
      Files_Suite.Support.Assert_Equal (Files.Model.Visible_Count (Model), 1, "note: keeps what has the word");
      Files.Model.Filtering.Set_Filter (Model, "note:office");
      Files.Controller.Sync_Grouping (Model, Settings);
      Files_Suite.Support.Assert_Equal (Files.Model.Visible_Count (Model), 0, "note: leaves out what has not");
      Files.Model.Filtering.Set_Filter (Model, "");
      Files_Suite.Support.Assert_Equal
        (Natural
           (Files.Refresh.Testing.Search_View
              (Disk.Root, "note:rome", Files.UI_Types.Search_Names, Settings).Items.Length), 1,
         "a search finds what has the word");

      Paths.Testing.Set_Label (Settings, One, Files.Preference_Types.Red);
      Paths.Testing.Set_Label (Settings, One, Files.Preference_Types.No_Label);
      Files_Suite.Support.Assert_Equal (Note_Of (Settings, One), Written, "a note stays when the label goes");
      Assert (Files.Model.Selection.Select_By_Path (Model, One), "the item is selected");
      Run (Files.Commands.Edit_Note_Command);
      Answer ("");
      Files_Suite.Support.Assert_Equal (Note_Of (Settings, One), "", "no text takes the note away");
      Assert (Paths.Path_Labels (Settings).Is_Empty, "nothing is kept about the path then");

      Files_Suite.Support.Assert_Equal
        (Files.Settings.Own_Commands.Exec_Of ("C:\Tools\run.exe %F", '\'), "C:\\Tools\\run.exe %F",
         "a backslash that separates folders stays one");
      Files_Suite.Support.Assert_Equal
        (Files.Settings.Own_Commands.Exec_Of ("/usr/bin/a\ b", '/'), "/usr/bin/a\ b",
         "elsewhere it makes the character after it literal");

      --  A command that can't be started is not kept; one that can is.
      Run (Files.Commands.Run_Own_Command);
      Answer ("Gone = " & Disk.Join (Dir, "no-such-program"));
      Assert (Settings.Commands.Is_Empty, "a command that does not start is not kept");
      Assert (Files.Model.Selection.Select_By_Path (Model, One), "the item is selected");
      Run (Files.Commands.Run_Own_Command);
      Answer ("My | tool = " & Disk.Output_Descriptors_Executable & " %F");
      Files_Suite.Support.Assert_Equal (Natural (Settings.Commands.Length), 1, "a command that ran is kept");
      declare
         Kept : constant Files.Settings.Own_Command := Read_Back.Commands (1);
      begin
         Files_Suite.Support.Assert_Equal (To_String (Kept.Name), "My | tool", "the file brings its name back");
         Files_Suite.Support.Assert_Equal
           (To_String (Kept.Line), Disk.Output_Descriptors_Executable & " %F", "the file brings its line back");
      end;
      Assert (Files.Model.Selection.Select_By_Path (Model, One), "the item is selected");
      Run (Files.Commands.Own_Command_1);
      Assert (Files.Model.Last_Error_Key (Model) = "",
              "the menu's first own command runs");
      Run (Files.Commands.Forget_Own_Command);
      Assert (Files.Model.Command_Palette.Prompt_Of (Model) = Files.Model.Prompt_Forget_Command,
              "which to forget is asked");
      Answer ("");
      Assert (Settings.Commands.Is_Empty, "the chosen command is forgotten");
      Disk.Reset_Root;
   end Test_Notes_And_Own_Commands;
