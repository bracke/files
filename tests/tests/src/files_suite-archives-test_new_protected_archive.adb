with Files.Controller.Testing;
with Files.Model.Command_Palette;
with Files.Model.Field_Selection;
with Files.Overlays.Command_Palette;
with Guikit.Input;
separate (Files_Suite.Archives)
   --  Compress with Password asks for it twice, and again when the two differ;
   --  the archive opens with it alone.
   procedure Test_New_Protected_Archive (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Model.Prompt_Kind;
      use type Zlib.Status_Code;
      package Palette renames Files.Model.Command_Palette;

      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Dir      : constant String := Join (Root, "new-protected");
      Model    : Files.Model.Window_Model;
      Step     : Files.Operation_Results.Operation_Result;
      Status   : Zlib.Status_Code;

      procedure Answer (Text : String) is
      begin
         Palette.Set_Query (Model, Text);
         Files.Overlays.Command_Palette.Ensure_Listed (Model);
         Step := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Return).Operation;
      end Answer;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Join (Dir, "bag/empty"));
      Write_Binary_File (Join (Dir, "bag/data.txt"), "payload");
      Files_Suite.Support.Models.Open_Folder (Model, Dir, Settings);
      Select_Name (Model, "bag");
      Files_Suite.Support.Models.Run_Command (Files.Commands.Compress_Protected_Command, Model);
      Assert (Palette.Prompt_Of (Model) = Files.Model.Prompt_New_Password, "the password is asked for");
      Answer ("one");
      Files_Suite.Support.Assert_Equal (Palette.First_Password (Model), "one", "and once more");
      Files_Suite.Support.Assert_Equal (Palette.Query (Model), "", "in an empty field");
      Palette.Set_Query (Model, "one");
      Files.Model.Field_Selection.Select_All (Model);
      Files_Suite.Support.Assert_Equal (Files.Model.Field_Selection.Selected_Text (Model), "", "it is not copied");
      Answer ("two");
      Assert (Palette.Passwords_Differed (Model) and then Palette.First_Password (Model) = "",
              "two that differ are asked for again");
      Assert (not Ada.Directories.Exists (Join (Dir, "bag.zip")), "and nothing is made");
      Answer ("one");
      Answer ("one");
      Step := Complete_Operation (Model, Settings, Step);
      Files_Suite.Support.Assert_Equal (Step.Status, Files.Operation_Results.Operation_Success, "then it is made");
      Assert (not Palette.Is_Open (Model), "the prompt is closed");
      Ada.Directories.Create_Directory (Join (Root, "out"));
      Zlib.Extract_Archive_File_To_Directory (Join (Dir, "bag.zip"), Join (Root, "out"), "", Status);
      Assert (Status = Zlib.Password_Required, "without the password it does not open");
      Zlib.Extract_Archive_File_To_Directory (Join (Dir, "bag.zip"), Join (Root, "out"), "one", Status);
      Assert (Status = Zlib.Ok and then File_Has_Bytes (Join (Root, "out/bag/data.txt"), "payload"),
              "with it, it does");
      Assert (Ada.Directories.Exists (Join (Root, "out/bag/empty")), "an empty folder included");
   end Test_New_Protected_Archive;
