with Files.Commands.Status;
with Files.Controller.Testing;
with Files.File_System;
with Files.Model.Command_Palette;
with Files.Overlays.Command_Palette;
with Files_Suite.Listings;
with Files_Suite.Support.Models;
with Guikit.Input;
separate (Files_Suite.Operations)
   --  A template chosen in the prompt is copied into the folder shown under
   --  its own name, the next free one the second time, and Undo removes it.
   procedure Test_New_From_Template (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Model.Prompt_Kind;
      package Palette renames Files.Model.Command_Palette;
      Settings  : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Templates : constant String := Join (Root, "templates");
      Work      : constant String := Join (Root, "work");
      Model     : Files.Model.Window_Model;

      --  Ask, type Text and press Enter, and see the work end.
      procedure Choose (Text : String) is
         Done : Files.Operation_Results.Operation_Result;
      begin
         Palette.Ask_Template (Model, Files_Suite.Listings.Load_Directory (Templates, Settings).Items, Templates);
         Palette.Set_Query (Model, Text);
         Files.Overlays.Command_Palette.Ensure_Listed (Model);
         Done := Complete_Operation
           (Model, Settings,
            Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Return).Operation);
         Assert (Done.Status = Files.Operation_Results.Operation_Success,
                 "the template is copied, got " & To_String (Done.Error_Key));
         Await_View (Model, Settings);
      end Choose;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Templates);
      Ada.Directories.Create_Path (Work);
      Write_Binary_File (Join (Templates, "Letter.txt"), "Dear");
      Write_Binary_File (Join (Templates, "Sheet.csv"), "a,b");
      Files_Suite.Support.Models.Open_Folder (Model, Work, Settings);

      Assert (Files.Commands.Status.Is_Enabled (Files.Commands.New_From_Template_Command, Model),
              "a folder can take a new file");
      Files_Suite.Support.Models.Run_Command (Files.Commands.New_From_Template_Command, Model);
      Assert (Palette.Prompt_Of (Model) = Files.Model.Prompt_Template, "which template is asked for");
      Palette.Close (Model);

      Palette.Ask_Template (Model, Files.Items.Item_Vectors.Empty_Vector, Templates);
      Files.Overlays.Command_Palette.Ensure_Listed (Model);
      Files_Suite.Support.Discard (Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Return));
      Assert (Palette.Is_Open (Model), "with no template there is nothing to choose");
      Palette.Close (Model);

      Choose ("lett");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Selected_Name (Model), "Letter.txt", "the new file has the template's name, selected");
      Files_Suite.Support.Assert_Equal
        (Ada.Directories.Size (Join (Work, "Letter.txt"))'Image, " 4", "and holds what it holds");
      Choose ("lett");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Selected_Name (Model), "Letter 2.txt", "the second has the next free name");
      Assert (Ada.Directories.Exists (Join (Templates, "Letter.txt")), "the template stays");

      Files_Suite.Support.Discard
        (Complete_Operation (Model, Settings, Files_Suite.Operation_Commands.Undo_Last (Model, Settings)));
      Assert (not Ada.Directories.Exists (Join (Work, "Letter 2.txt")), "Undo removes the new file");
      Assert (Ada.Directories.Exists (Join (Work, "Letter.txt")), "and only that");
   end Test_New_From_Template;
