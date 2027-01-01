with Files.Controller.Testing;
with Files.Jobs.Helper_Modes;
with Files.Model.Command_Palette;
with Files.Model.Field_Selection;
with Files.Overlays.Command_Palette;
with Guikit.Input;
separate (Files_Suite.Archives)
   --  A protected archive asks for its password, again while it is wrong, and
   --  is extracted with the right one, with those selected after it.
   procedure Test_Protected_Archives (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Model.Prompt_Kind;
      use type Zlib.Status_Code;
      package Palette renames Files.Model.Command_Palette;

      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Dir      : constant String := Join (Root, "protected");
      Payload  : constant String := [1 .. 5_000 => 'p'];
      Secret   : constant String := " ge heim" & Character'Val (16#C3#) & Character'Val (16#A9#);
      Model    : Files.Model.Window_Model;
      Step     : Files.Operation_Results.Operation_Result;
      Status   : Zlib.Status_Code;

      --  A folder is not read again under an open prompt.
      procedure Await_Unless_Asked is
      begin
         if not Palette.Is_Open (Model) then
            Await_View (Model, Settings);
         end if;
      end Await_Unless_Asked;

      --  Type Text into the prompt and press Enter, and see the work end.
      procedure Answer (Text : String) is
      begin
         Palette.Set_Query (Model, Text);
         Files.Overlays.Command_Palette.Ensure_Listed (Model);
         Step := Complete_Operation
           (Model, Settings,
            Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Return).Operation);
         Await_Unless_Asked;
      end Answer;

      procedure Extract_Selection is
      begin
         Step := Complete_Operation (Model, Settings, Operation_Commands.Extract_Selected (Model, Settings));
         Await_Unless_Asked;
      end Extract_Selection;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Dir);
      Write_Binary_File (Join (Root, "data.txt"), Payload);
      for Name of Zlib.Text_Array'[To_Unbounded_String ("a.zip"), To_Unbounded_String ("c.zip")] loop
         Zlib.ZIP_File
           (Join (Root, "data.txt"), Join (Dir, To_String (Name)), "data.txt", Zlib.ZIP_Deflate, Status,
            Password => Secret);
         Assert (Status = Zlib.Ok, "a protected archive is written");
      end loop;
      Zlib.ZIP_File (Join (Root, "data.txt"), Join (Dir, "b.zip"), "data.txt", Zlib.ZIP_Deflate, Status);
      Assert (Status = Zlib.Ok, "an open archive is written");

      Files_Suite.Support.Models.Open_Folder (Model, Dir, Settings);
      Files.Model.Selection.Select_All_Visible (Model);
      Extract_Selection;
      Files_Suite.Support.Assert_Equal
        (Step.Status, Files.Operation_Results.Operation_Failed, "without its password nothing is extracted");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Last_Error_Key (Model), Files.Operations.Archives.Password_Needed_Key, "which is said");
      Assert (Palette.Prompt_Of (Model) = Files.Model.Prompt_Password, "the password is asked for");
      Assert (Natural (Palette.Protected_Archives (Model).Length) = 3, "for the archive and those after it");
      Assert (not Palette.Password_Was_Wrong (Model), "none was given yet");

      Palette.Set_Query (Model, Secret);
      Files.Model.Field_Selection.Select_All (Model);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Field_Selection.Selected_Text (Model), "", "a password is not copied");

      Answer ("wrong");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Last_Error_Key (Model), Files.Operations.Archives.Password_Wrong_Key, "a wrong one is said");
      Assert (Palette.Prompt_Of (Model) = Files.Model.Prompt_Password and then Palette.Password_Was_Wrong (Model),
              "and it is asked for again");
      Files_Suite.Support.Assert_Equal (Palette.Query (Model), "", "the field is empty again");
      Assert (not Ada.Directories.Exists (Join (Dir, "a")), "nothing is left behind");

      Answer (Secret);
      Files_Suite.Support.Assert_Equal
        (Step.Status, Files.Operation_Results.Operation_Success, "the right one extracts them");
      Assert (not Palette.Is_Open (Model), "nothing more is asked");
      for Name of Zlib.Text_Array'
        [To_Unbounded_String ("a"), To_Unbounded_String ("b"), To_Unbounded_String ("c")]
      loop
         Assert (File_Has_Bytes (Join (Join (Dir, To_String (Name)), "data.txt"), Payload),
                 To_String (Name) & " is extracted");
      end loop;

      --  Typed for what was asked about, whatever is chosen meanwhile.
      Files_Suite.Support.Models.Open_Folder (Model, Dir, Settings);
      Select_Name (Model, "a.zip");
      Extract_Selection;
      Files.Model.Command_Palette.Close (Model);
      Assert (Palette.Protected_Archives (Model).Is_Empty, "a prompt closed forgets what it was for");

      --  Longer than can be handed over: it stays to be corrected.
      Extract_Selection;
      Palette.Set_Query (Model, [1 .. Files.Jobs.Helper_Modes.Max_Secret + 1 => 'x']);
      Files.Overlays.Command_Palette.Ensure_Listed (Model);
      Files_Suite.Support.Discard (Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Return));
      Assert (Palette.Is_Open (Model), "a password too long is not taken");
   end Test_Protected_Archives;
