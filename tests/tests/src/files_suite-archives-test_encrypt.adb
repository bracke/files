with Files.Controller.Testing;
with Files.Model.Command_Palette;
with Files.Overlays.Command_Palette;
with Guikit.Input;
separate (Files_Suite.Archives)
   --  Encrypt makes a 7z archive whose files and names need the password:
   --  neither is seen without it, and with it the archive is extracted.
   procedure Test_Encrypt (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Model.Prompt_Kind;
      use type Zlib.Status_Code;
      package Palette renames Files.Model.Command_Palette;

      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Dir      : constant String := Join (Root, "encrypted");
      Made     : constant String := Join (Dir, "diary.7z");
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
      Ada.Directories.Create_Path (Dir);
      Write_Binary_File (Join (Dir, "diary.txt"), "dear diary");
      Files_Suite.Support.Models.Open_Folder (Model, Dir, Settings);
      Select_Name (Model, "diary.txt");
      Files_Suite.Support.Models.Run_Command (Files.Commands.Encrypt_Selected_Command, Model);
      Assert (Palette.Prompt_Of (Model) = Files.Model.Prompt_Encrypt, "the password is asked for");
      Answer ("key");
      Assert (Palette.Prompt_Of (Model) = Files.Model.Prompt_Encrypt
              and then Palette.First_Password (Model) = "key",
              "and once more, for the same command");
      Answer ("key");
      Files_Suite.Support.Assert_Equal
        (Complete_Operation (Model, Settings, Step).Status, Files.Operation_Results.Operation_Success, "it is made");
      Assert (Ada.Directories.Exists (Made), "beside the file");
      Assert (Ada.Directories.Exists (Join (Dir, "diary.txt")), "the file stays");
      declare
         Seen : constant Zlib.Archive_Entry_Array := Zlib.List_Archive_File_Entries (Made, "", Status);
      begin
         Assert (Status /= Zlib.Ok and then Seen'Length = 0, "no name is seen without the password");
      end;
      Ada.Directories.Create_Directory (Join (Root, "out"));
      Zlib.Extract_Archive_File_To_Directory (Made, Join (Root, "out"), "key", Status);
      Assert (Status = Zlib.Ok and then File_Has_Bytes (Join (Root, "out/diary.txt"), "dear diary"),
              "with it, it opens");

      --  And files itself opens it again, asking for the password.
      Ada.Directories.Delete_File (Join (Dir, "diary.txt"));
      Files_Suite.Support.Models.Open_Folder (Model, Dir, Settings);
      Select_Name (Model, "diary.7z");
      Step := Complete_Operation (Model, Settings, Operation_Commands.Extract_Selected (Model, Settings));
      Assert (Palette.Prompt_Of (Model) = Files.Model.Prompt_Password, "Extract asks for the password");
      Answer ("key");
      Files_Suite.Support.Assert_Equal
        (Complete_Operation (Model, Settings, Step).Status, Files.Operation_Results.Operation_Success,
         "and extracts it");
   end Test_Encrypt;
