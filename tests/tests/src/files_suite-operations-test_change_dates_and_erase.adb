with Files.Commands.Status;
with Files.Controller.Testing;
with Files.Model.Command_Palette;
with Files.Overlays.Command_Palette;
with Files.Prompts;
with Files_Suite.Support.Models;
with Guikit.Input;
with Hostkit.Fs;
separate (Files_Suite.Operations)
   --  The date typed in the prompt becomes that of everything selected, and
   --  Undo and Redo go back and forth; Overwrite and Delete removes what is
   --  selected once it is confirmed, and leaves a file's other name whole.
   procedure Test_Change_Dates_And_Erase (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Model.Prompt_Kind;
      package Palette renames Files.Model.Command_Palette;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Dir      : constant String := Join (Root, "dated");
      Model    : Files.Model.Window_Model;

      function Date_Of (Name : String) return String is
        (Files.Prompts.Time_Text (Ada.Directories.Modification_Time (Join (Dir, Name))));

      --  Run Command, type Text into the Prompt it opens, and press Enter.
      function Asked
        (Command : Files.Commands.Command_Id; Prompt : Files.Model.Prompt_Kind; Text : String)
         return Files.Operation_Results.Operation_Status is
      begin
         Assert (Files.Commands.Status.Is_Enabled (Command, Model), Command'Image & " is offered");
         Files_Suite.Support.Models.Run_Command (Command, Model);
         Assert (Palette.Prompt_Of (Model) = Prompt, Command'Image & " asks first");
         Palette.Set_Query (Model, Text);
         Files.Overlays.Command_Palette.Ensure_Listed (Model);
         return Status : constant Files.Operation_Results.Operation_Status :=
           Complete_Operation
             (Model, Settings,
              Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Return).Operation).Status
         do
            Await_View (Model, Settings);
         end return;
      end Asked;

      procedure Step (Started : Files.Operation_Results.Operation_Result; What : String) is
      begin
         Assert (Complete_Operation (Model, Settings, Started).Status = Files.Operation_Results.Operation_Success,
                 What);
         Await_View (Model, Settings);
      end Step;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Join (Dir, "folder/inner"));
      Write_Binary_File (Join (Dir, "a.txt"), "a secret");
      Write_Binary_File (Join (Dir, "folder/inner/b.txt"), "another");
      Files_Suite.Support.Models.Open_Folder (Model, Dir, Settings);
      declare
         Before : constant String := Date_Of ("a.txt");
      begin
         Files.Model.Selection.Select_All_Visible (Model);
         Assert
           (Asked (Files.Commands.Change_Date_Command, Files.Model.Prompt_Change_Date, "2001-07-08 09:10:11")
            = Files.Operation_Results.Operation_Success,
            "the date is changed");
         Files_Suite.Support.Assert_Equal (Date_Of ("a.txt"), "2001-07-08 09:10:11", "the file's");
         Files_Suite.Support.Assert_Equal (Date_Of ("folder"), "2001-07-08 09:10:11", "and the folder's");
         Assert (Files.Model.Selection.Selected_Count (Model) = 2, "both stay selected");
         Files_Suite.Support.Assert_Equal (Files.Model.Last_Error_Key (Model), "", "with nothing to say");
         Step (Files_Suite.Operation_Commands.Undo_Last (Model, Settings), "it is undone");
         Files_Suite.Support.Assert_Equal (Date_Of ("a.txt"), Before, "back to when it was");
         Step (Files_Suite.Operation_Commands.Redo_Last (Model, Settings), "and done again");
         Files_Suite.Support.Assert_Equal (Date_Of ("folder"), "2001-07-08 09:10:11", "to the date typed");
      end;

      --  A second name of a file keeps what it holds.
      if not Hostkit.Fs.Create_Hard_Link (Join (Dir, "a.txt"), Join (Root, "other.txt")) then
         Files_Suite.Support.Disk.Link_Not_Made ("Test_Change_Dates_And_Erase");
         return;
      end if;
      Files.Model.Selection.Select_All_Visible (Model);
      Assert
        (Asked (Files.Commands.Erase_Selected_Command, Files.Model.Prompt_Erase, "")
         = Files.Operation_Results.Operation_Success,
         "what is selected is erased");
      Assert (not Ada.Directories.Exists (Join (Dir, "a.txt"))
              and then not Ada.Directories.Exists (Join (Dir, "folder")),
              "nothing of it is left");
      Files_Suite.Support.Assert_Equal
        (Project_Tools.Files.Read_Raw_File (Join (Root, "other.txt")), "a secret", "the file's other name is whole");
   end Test_Change_Dates_And_Erase;
