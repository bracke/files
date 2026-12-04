with Files_Suite.Support.Disk;
with Files_Suite.Support.Guards;
with Files_Suite.Support.Models;
with Files_Suite.Listings;
with Files.Jobs.Process;
with Files.Model.Jobs;
with Files.Model.Recent;
with Files.Operation_Results;
with Files.Settings.Path_References;
with Files.Settings.Path_References.Testing;
with Files.Settings.Storage;
with Files.Settings.Storage.Testing;
with Files_Suite.Support.Timing;
with Ada.Environment_Variables;
with Project_Tools.Files;
separate (Files_Suite.Interaction)
   --  What a window's jobs moved, renamed or removed before it closed is
   --  followed as it closes (Controller.End_Window): moves still queued go
   --  into its one settings write, even with the size unchanged; and an
   --  operation helper whose work was done when the window closed, though no
   --  frame had read its outcome yet, has what it moved read and followed.
   --  The labels then stand on the paths the items are at, not on the paths
   --  they left, where a new file would take them.
   procedure Test_Closing_Window_Follows_Its_Moves (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Files_Suite.Support.Disk;
      use type Files.Operation_Results.Operation_Status;
      Path        : constant String := Join (Root, "closing.conf");
      Photo       : constant String := Join (Root, "photo.txt");
      Trash_Home  : constant String := Root & "_closing_trash";
      Settings    : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model       : Files.Model.Window_Model;
      Environment : Files_Suite.Support.Guards.Environment_Guard;

      function Labeled_Anywhere return Boolean is
        (for some Entry_Label of Files.Settings.Path_References.Path_Labels (Settings) =>
           Entry_Label.Label = Files.Preference_Types.Purple);
   begin
      Reset_Root;
      Files_Suite.Support.Guards.Save (Environment, "XDG_DATA_HOME");
      Files_Suite.Support.Guards.Save (Environment, "FILES_TRASH_BACKEND");
      Ada.Environment_Variables.Set ("FILES_TRASH_BACKEND", "xdg");
      Ada.Environment_Variables.Set ("XDG_DATA_HOME", Trash_Home);
      Project_Tools.Files.Delete_Tree (Trash_Home);

      --  A move still queued as the window closes, the size the stored one:
      --  one write, the label following the move.
      Files.Model.Initialize (Model, "/", Files.Items.Item_Vectors.Empty_Vector, "/");
      Files.Settings.Path_References.Testing.Set_Label (Settings, "/d/a", Files.Preference_Types.Purple);
      Files.Model.Recent.Note_Path_Move (Model, "/d/a", "/e/a");
      declare
         Before : constant Natural := Files.Settings.Storage.Testing.Files_Written;
      begin
         Files.Controller.End_Window (Model, Settings, Path, Settings.Window_Width, Settings.Window_Height);
         Files_Suite.Support.Assert_Equal
           (Files.Settings.Storage.Testing.Files_Written - Before, 1, "a closing window writes its moves once");
      end;
      Assert (Files.Settings.Path_References.Testing.Label_Of (Settings, "/e/a") = Files.Preference_Types.Purple
              and then Files.Settings.Path_References.Testing.Label_Of (Settings, "/d/a")
                = Files.Preference_Types.No_Label,
              "the label follows the move a closing window had queued");
      Assert (Files.Settings.Path_References.Testing.Label_Of
                (Files.Settings.Storage.Load_File (Path).Settings, "/e/a") = Files.Preference_Types.Purple,
              "and the file holds it");
      Assert (Files.Model.Recent.Take_Path_Moves (Model).Is_Empty, "the queue is taken");

      --  A trash helper that finished before the window closed, its outcome
      --  not yet read by any frame: the window reads it as it closes, and
      --  the label goes with the file into the trash.
      Settings := Files.Settings.Default_Settings;
      Write_File (Photo, "x");
      Files.Settings.Path_References.Testing.Set_Label (Settings, Photo, Files.Preference_Types.Purple);
      Files.Model.Initialize (Model, Root, Files_Suite.Listings.Load_Directory (Root, Settings).Items, Root);
      Files.Model.Jobs.Set_Background_Transfers (Model, True);
      Files_Suite.Support.Models.Select_Name (Model, "photo.txt");
      declare
         Started  : constant Files.Operation_Results.Operation_Result :=
           Operation_Commands.Delete_Selected (Model, Settings);
         Finished : Boolean := False;
         Asked    : Boolean;
      begin
         Assert (Started.Status = Files.Operation_Results.Operation_Success
                 and then Files.Model.Jobs.Foreground_Job_Is_Active (Model),
                 "the trash runs in a helper");
         for Attempt in Files_Suite.Support.Timing.Polling loop
            Files.Jobs.Process.Poll (Files.Model.Jobs.Background_Operation (Model), Finished, Asked);
            exit when Finished;
         end loop;
         Assert (Finished, "the helper finishes");
      end;
      Assert (not Ada.Directories.Exists (Photo), "the helper moved the photo to the trash");
      Assert (Files.Model.Jobs.Foreground_Job_Is_Active (Model), "no frame has read its outcome yet");
      Files.Controller.End_Window (Model, Settings, Path, Settings.Window_Width, Settings.Window_Height);
      Assert (not Files.Model.Jobs.Foreground_Job_Is_Active (Model), "the closing window ends the job");
      Assert (Files.Settings.Path_References.Testing.Label_Of (Settings, Photo) = Files.Preference_Types.No_Label,
              "the trashed photo's old path keeps no label for a new file to take");
      Assert (Labeled_Anywhere, "the label went with the file into the trash");
      Project_Tools.Files.Delete_Tree (Trash_Home);
   exception
      when others =>
         Files.Controller.Release_Jobs (Model);
         Project_Tools.Files.Delete_Tree (Trash_Home);
         raise;
   end Test_Closing_Window_Follows_Its_Moves;
