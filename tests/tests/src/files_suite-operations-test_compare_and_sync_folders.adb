with Files.Commands.Status;
with Files.Controller.Testing;
with Files.Extracting;
with Files.File_System.Folder_Comparison;
with Files.Folder_Differences;
with Ada.Calendar;
with Files.Model.Command_Palette;
with Files.Model.Quick_Look;
with Files.Overlays.Command_Palette;
with Files_Suite.Support.Models;
with Guikit.Input;
with Hostkit.Fs;
with Files.File_System.Entry_Times;
with Hostkit.Metadata_Copy;
separate (Files_Suite.Operations)
   --  Two folders are compared all the way down; what one lacks or has older
   --  is copied from the other, nothing newer is replaced and nothing
   --  deleted, and one Undo takes all of it back.
   procedure Test_Compare_And_Sync_Folders (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Files.Folder_Differences;
      use type Files.Model.Prompt_Kind;
      package Palette renames Files.Model.Command_Palette;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Dir      : constant String := Join (Root, "pair");
      Left     : constant String := Join (Dir, "left");
      Right    : constant String := Join (Dir, "right");
      Model    : Files.Model.Window_Model;

      function Kept (Path : String) return String is (Project_Tools.Files.Read_Raw_File (Path));

      --  Write Text to Path, changed Hours ago.
      procedure Put (Path, Text : String; Hours : Natural) is
         use type Ada.Calendar.Time;
         Before, After : Hostkit.Metadata_Copy.Entry_Times;
         Identity      : Files.Types.UString;
      begin
         Write_Binary_File (Path, Text);
         Assert
           (Files.File_System.Entry_Times.Set_Modified
              (Path, Ada.Calendar.Clock - 3_600.0 * Hours, Before, After, Identity).Success,
            "it is dated back");
      end Put;

      function Found return Comparison is (Files.File_System.Folder_Comparison.Compared (Left, Right));

      function Image (What : Comparison) return String is
         Text : Unbounded_String;
      begin
         for Item of What.Entries loop
            Append (Text, To_String (Item.Path) & "=" & Item.Kind'Image & " ");
         end loop;
         return To_String (Text);
      end Image;

      --  Open the prompt, hand it the comparison, and take its row number Row.
      function Choose (Row : Positive) return Files.Controller.Controller_Result is
         Unused : Files.Controller.Controller_Result;
      begin
         Files.Model.Selection.Select_All_Visible (Model);
         Assert (Files.Commands.Status.Is_Enabled (Files.Commands.Compare_Folders_Command, Model),
                 "two folders can be compared");
         Files_Suite.Support.Models.Run_Command (Files.Commands.Compare_Folders_Command, Model);
         Assert (Palette.Prompt_Of (Model) = Files.Model.Prompt_Sync_Folders and then Palette.Wants_Comparison (Model),
                 "and are, before anything is asked");
         Palette.Set_Comparison (Model, Found);
         Files.Overlays.Command_Palette.Ensure_Listed (Model);
         for Step in 2 .. Row loop
            Unused := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Down);
         end loop;
         return Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Return);
      end Choose;

      procedure Sync (Row : Positive) is
         Result : constant Files.Controller.Controller_Result := Choose (Row);
      begin
         Files_Suite.Support.Assert_Equal
           (Result.Operation.Status, Files.Operation_Results.Operation_Success, "the copying begins");
         Assert
           (Files_Suite.Support.Models.Finish_Paste (Model, Settings).Status
            = Files.Operation_Results.Operation_Success,
            "and ends");
         Await_View (Model, Settings);
         Files_Suite.Support.Assert_Equal (Files.Model.Last_Error_Key (Model), "", "with nothing to say");
      end Sync;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Join (Left, "both/deep"));
      Ada.Directories.Create_Path (Join (Right, "both/deep"));
      Ada.Directories.Create_Path (Join (Left, "only/inner"));
      Put (Join (Left, "both/deep/left.txt"), "new left", 1);
      Put (Join (Right, "both/deep/left.txt"), "old", 9);
      Put (Join (Left, "both/right.txt"), "old", 9);
      Put (Join (Right, "both/right.txt"), "new right", 1);
      Put (Join (Left, "both/alike.txt"), "alike", 9);
      Put (Join (Right, "both/alike.txt"), "alike", 1);
      Put (Join (Left, "only/inner/a.txt"), "a", 5);
      Put (Join (Right, "b.txt"), "b", 5);
      Put (Join (Left, "mixed"), "a file", 5);
      Ada.Directories.Create_Path (Join (Right, "mixed"));
      Files_Suite.Support.Assert_Equal
        (Image (Found),
         "b.txt=ONLY_RIGHT "
         & Hostkit.Fs.Join (Hostkit.Fs.Join ("both", "deep"), "left.txt") & "=LEFT_NEWER "
         & Hostkit.Fs.Join ("both", "right.txt") & "=RIGHT_NEWER mixed=UNCLEAR only=ONLY_LEFT ",
         "how they differ");
      Assert (Found.Is_Whole and then Found.Read, "everything was compared");
      Assert (not Files.File_System.Folder_Comparison.Compared (Left, Right, Limit => 0.0).Is_Whole,
              "a comparison cut short says so");
      Assert (not Files.File_System.Folder_Comparison.Compared (Left, Join (Dir, "none")).Read,
              "a missing folder is not read");

      Files_Suite.Support.Models.Open_Folder (Model, Dir, Settings);
      declare
         Unused : constant Files.Controller.Controller_Result := Choose (1);
         Work   : constant String := Files.Model.Quick_Look.Take_Text_Work (Model);
      begin
         Assert (Work /= "", "the differences are shown as a text");
         Assert (Files.Extracting.Title_Key (Work) = "compare_folders.title", "called what it is");
         Files.Extracting.Discard (Work);
      end;

      Sync (2);
      Files_Suite.Support.Assert_Equal (Kept (Join (Right, "both/deep/left.txt")), "new left", "the newer is copied");
      Files_Suite.Support.Assert_Equal (Kept (Join (Right, "only/inner/a.txt")), "a", "what was missing is");
      Files_Suite.Support.Assert_Equal (Kept (Join (Right, "both/right.txt")), "new right", "the newer there stays");
      Assert (not Ada.Directories.Exists (Join (Left, "b.txt")), "the other way nothing is copied");
      Assert (Ada.Directories.Exists (Join (Right, "b.txt")), "and nothing deleted");

      Assert
        (Complete_Operation (Model, Settings, Files_Suite.Operation_Commands.Undo_Last (Model, Settings)).Status
         = Files.Operation_Results.Operation_Success,
         "it is undone");
      Await_View (Model, Settings);
      Files_Suite.Support.Assert_Equal (Kept (Join (Right, "both/deep/left.txt")), "old", "the old one is back");
      Assert (not Ada.Directories.Exists (Join (Right, "only")), "the copy is gone");

      Sync (4);
      Files_Suite.Support.Assert_Equal (Image (Found), "mixed=UNCLEAR ", "both ways leaves only what is unclear");
      Files_Suite.Support.Assert_Equal (Kept (Join (Left, "both/right.txt")), "new right", "the newest is in both");
   end Test_Compare_And_Sync_Folders;
