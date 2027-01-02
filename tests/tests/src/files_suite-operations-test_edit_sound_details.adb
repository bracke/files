with Files.Commands.Status;
with Files.Controller.Testing;
with Files.File_System.Sound_Tags;
with Files.Media_Facts;
with Files.Model.Command_Palette;
with Files.Overlays.Command_Palette;
with Files_Suite.Support.Models;
with Guikit.Input;
separate (Files_Suite.Operations)
   --  What a music file says of itself is listed, one of it typed anew and
   --  written, in every kind of file there is a sample of; Undo brings back
   --  the very file there was.
   procedure Test_Edit_Sound_Details (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Model.Prompt_Kind;
      package Palette renames Files.Model.Command_Palette;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Dir      : constant String := Join (Root, "songs");
      --  With a letter of two bytes, and the sign that parts a name from its value.
      Words    : constant String := "K" & Character'Val (16#C3#) & Character'Val (16#B6#) & "ln = here";
      Model    : Files.Model.Window_Model;

      function Says (Name : String; Field : Files.Media_Facts.Sound_Field) return String is
         Details : Files.Media_Facts.Sound_Details;
      begin
         Assert (Files.File_System.Sound_Tags.Read (Join (Dir, Name), Details), Name & " is read");
         return To_String (Details (Field));
      end Says;

      --  Choose Field of Name in the prompts and type Text for it.
      procedure Change (Name : String; Field : Files.Media_Facts.Sound_Field; Text : String) is
         Details : Files.Media_Facts.Sound_Details;
         Listed  : Files.Types.String_Vectors.Vector;
         Before  : constant String := Says (Name, Field);
         Result  : Files.Controller.Controller_Result;
      begin
         Select_Name (Model, Name);
         Assert (Files.Commands.Status.Is_Enabled (Files.Commands.Edit_Sound_Details_Command, Model),
                 Name & " can be changed");
         Files_Suite.Support.Models.Run_Command (Files.Commands.Edit_Sound_Details_Command, Model);
         Files_Suite.Support.Assert_Equal (Palette.Names_Wanted_Of (Model), Join (Dir, Name), "it is to be read");
         Assert (Files.File_System.Sound_Tags.Read (Join (Dir, Name), Details), "and is");
         for Value of Details loop
            Listed.Append (Value);
         end loop;
         Palette.Set_Archive_Names (Model, Listed, Readable => True);
         Files.Overlays.Command_Palette.Ensure_Listed (Model);
         for Step in 1 .. Files.Media_Facts.Sound_Field'Pos (Field) loop
            Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Down);
         end loop;
         Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Return);
         Assert (Palette.Prompt_Of (Model) = Files.Model.Prompt_Sound_Value, "its new text is asked for");
         Files_Suite.Support.Assert_Equal (Palette.Query (Model), Before, "beginning as what it says");
         if Before /= "" then
            Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Backspace);
            Files_Suite.Support.Assert_Equal (Palette.Query (Model), "", "selected, so that typing replaces it");
         end if;
         Palette.Set_Query (Model, Text);
         Files.Overlays.Command_Palette.Ensure_Listed (Model);
         Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Return);
         Assert
           (Complete_Operation (Model, Settings, Result.Operation).Status = Files.Operation_Results.Operation_Success,
            Name & " is written: " & Files.Model.Last_Error_Key (Model));
         Await_View (Model, Settings);
         Files_Suite.Support.Assert_Equal (Files.Model.Last_Error_Key (Model), "", "with nothing to say");
         Files_Suite.Support.Assert_Equal (Says (Name, Field), Text, Name & " says so");
         Files_Suite.Support.Assert_Equal (Files.Model.Selection.Selected_Name (Model), Name, "and is selected");
      end Change;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Dir);
      for Name of Files.Types.String_Vectors.Vector'
        ([To_Unbounded_String ("short.flac"), To_Unbounded_String ("short.ogg"),
          To_Unbounded_String ("short.wav"), To_Unbounded_String ("short.caf")])
      loop
         Ada.Directories.Copy_File ("testfiles/audio/" & To_String (Name), Join (Dir, To_String (Name)));
         Files_Suite.Support.Models.Open_Folder (Model, Dir, Settings);
         declare
            Before : constant String := Project_Tools.Files.Read_Raw_File (Join (Dir, To_String (Name)));
            Artist : constant String := Says (To_String (Name), Files.Media_Facts.Artist);
         begin
            Change (To_String (Name), Files.Media_Facts.Title, "First");
            Assert
              (Complete_Operation
                 (Model, Settings, Files_Suite.Operation_Commands.Undo_Last (Model, Settings)).Status
               = Files.Operation_Results.Operation_Success,
               "it is undone");
            Await_View (Model, Settings);
            Assert (Project_Tools.Files.Read_Raw_File (Join (Dir, To_String (Name))) = Before,
                    To_String (Name) & " is the file it was");
            Change (To_String (Name), Files.Media_Facts.Title, Words);
            Files_Suite.Support.Assert_Equal
              (Says (To_String (Name), Files.Media_Facts.Artist), Artist, "the artist is untouched");
            Change (To_String (Name), Files.Media_Facts.Title, "");
         end;
      end loop;

      Write_Binary_File (Join (Dir, "broken.mp3"), "not music");
      declare
         Details : Files.Media_Facts.Sound_Details;
      begin
         Assert (not Files.File_System.Sound_Tags.Read (Join (Dir, "broken.mp3"), Details)
                 and then Length (Details (Files.Media_Facts.Title)) = 0,
                 "a broken one is refused");
      end;
   end Test_Edit_Sound_Details;
