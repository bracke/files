with Files.Commands.Status;
with Files.Controller.Testing;
with Files.Model.Command_Palette;
with Files.Operations.Archives.Listing;
with Files.Overlays.Command_Palette;
with Files.Types;
with Guikit.Input;
with Hostkit.Fs;
separate (Files_Suite.Archives)
   --  One file or folder chosen in an archive is extracted alone, beside the
   --  archive and under its own name; a protected one asks for the password.
   procedure Test_Extract_Entry (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Model.Prompt_Kind;
      use type Zlib.Status_Code;
      package Palette renames Files.Model.Command_Palette;

      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Dir      : constant String := Join (Root, "entries");
      Source   : constant String := Join (Dir, "set");
      Model    : Files.Model.Window_Model;
      Step     : Files.Operation_Results.Operation_Result;
      Status   : Zlib.Status_Code;

      --  Open the prompt for Archive and hand it the names as the window does.
      procedure Ask (Archive : String) is
         Found : constant Files.Operations.Archives.Listing.Entry_Names :=
           Files.Operations.Archives.Listing.Names_In (Join (Dir, Archive));
      begin
         Files_Suite.Support.Models.Open_Folder (Model, Dir, Settings);
         Select_Name (Model, Archive);
         Assert (Files.Commands.Status.Is_Enabled (Files.Commands.Extract_Entry_Command, Model),
                 Archive & " can be asked about");
         Files_Suite.Support.Models.Run_Command (Files.Commands.Extract_Entry_Command, Model);
         Assert (Palette.Prompt_Of (Model) = Files.Model.Prompt_Extract_Entry, "what to extract is asked for");
         Files_Suite.Support.Assert_Equal
           (Palette.Names_Wanted_Of (Model), Join (Dir, Archive), "its names are waited for");
         Assert (Found.Read, Archive & " is read");
         Palette.Set_Archive_Names (Model, Found.Names, Found.Read);
         Files_Suite.Support.Assert_Equal (Palette.Names_Wanted_Of (Model), "", "and no longer once given");
      end Ask;

      --  Type Text and press Enter, and see the work end.
      procedure Answer (Text : String) is
      begin
         Palette.Set_Query (Model, Text);
         Files.Overlays.Command_Palette.Ensure_Listed (Model);
         Step := Complete_Operation
           (Model, Settings,
            Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Return).Operation);
         if not Palette.Is_Open (Model) then
            Await_View (Model, Settings);
         end if;
      end Answer;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Join (Source, "inner"));
      Write_Binary_File (Join (Source, "top.txt"), "top");
      Write_Binary_File (Join (Source, "inner/deep.txt"), "deep");
      Write_Binary_File (Join (Source, "inner/more.txt"), "more");
      Files_Suite.Support.Models.Open_Folder (Model, Dir, Settings);
      for Format in Files.Operations.Archives.New_Archive_Format loop
         Select_Name (Model, "set");
         Step := Complete_Operation (Model, Settings, Operation_Commands.Compress_Selected (Model, Settings, Format));
         Files_Suite.Support.Assert_Equal
           (Step.Status, Files.Operation_Results.Operation_Success, "an archive is written");
         Await_View (Model, Settings);
      end loop;

      for Name of Files.Types.String_Vectors.Vector'
        [To_Unbounded_String ("set.zip"), To_Unbounded_String ("set.7z"), To_Unbounded_String ("set.tar.zst"),
         To_Unbounded_String ("set.tar.gz"), To_Unbounded_String ("set.tar.xz")]
      loop
         Ask (To_String (Name));
         Answer ("DEEP");
         Files_Suite.Support.Assert_Equal
           (Step.Status, Files.Operation_Results.Operation_Success, "a file of " & To_String (Name) & " is extracted");
         Assert (File_Has_Bytes (Join (Dir, "deep.txt"), "deep"), "beside it, under its own name");
         Assert (not Ada.Directories.Exists (Join (Dir, "top.txt"))
                 and then not Ada.Directories.Exists (Join (Dir, "more.txt")), "and nothing else");
         Files_Suite.Support.Assert_Equal
           (To_String (Files.Model.Selection.Selected_Item (Model).Name), "deep.txt", "it is selected");
         Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings));
         Assert (not Ada.Directories.Exists (Join (Dir, "deep.txt")), "undone, it is gone");

         Ask (To_String (Name));
         Answer ("set/inner/");
         Assert (File_Has_Bytes (Join (Dir, "inner/deep.txt"), "deep")
                 and then File_Has_Bytes (Join (Dir, "inner/more.txt"), "more"),
                 "a folder of " & To_String (Name) & " is extracted whole");
         Assert (not Ada.Directories.Exists (Join (Dir, "inner/top.txt")), "without what lies beside it");
         Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings));
         Assert (not Ada.Directories.Exists (Join (Dir, "inner")), "undone, it is gone too");
      end loop;

      --  Chosen in the command palette, the question takes its place there.
      Files_Suite.Support.Models.Open_Folder (Model, Dir, Settings);
      Select_Name (Model, "set.zip");
      Palette.Open (Model);
      Palette.Set_Query (Model, "file.extract_entry");
      Files.Overlays.Command_Palette.Ensure_Listed (Model);
      Files_Suite.Support.Discard (Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Return));
      Assert (Palette.Is_Open (Model) and then Palette.Prompt_Of (Model) = Files.Model.Prompt_Extract_Entry,
              "the palette stays open to ask");
      Palette.Close (Model);

      --  A name taken is not written over, and no match does nothing.
      Write_Binary_File (Join (Dir, "deep.txt"), "mine");
      Ask ("set.zip");
      Answer ("no such name");
      Assert (Palette.Is_Open (Model), "without a match the prompt stays");
      Answer ("deep");
      Assert (File_Has_Bytes (Join (Dir, "deep.txt"), "mine"), "a file there stays as it is");
      Assert (File_Has_Bytes (Join (Dir, "deep (1).txt"), "deep"), "and the new one is numbered");

      --  The password is asked for that one file.
      Zlib.ZIP_File
        (Join (Source, "top.txt"), Join (Dir, "locked.zip"), "in/secret.txt", Zlib.ZIP_Deflate, Status,
         Password => "key");
      Assert (Status = Zlib.Ok, "a protected archive is written");
      Ask ("locked.zip");
      Answer ("secret");
      Assert (Palette.Prompt_Of (Model) = Files.Model.Prompt_Password, "its password is asked for");
      Files_Suite.Support.Assert_Equal (Palette.Protected_Entry (Model), "in/secret.txt", "for the chosen file");
      Answer ("key");
      Assert (File_Has_Bytes (Join (Dir, "secret.txt"), "top"), "which alone is extracted");
      Assert (not Ada.Directories.Exists (Hostkit.Fs.Join (Dir, "locked")), "not the whole archive");
   end Test_Extract_Entry;
