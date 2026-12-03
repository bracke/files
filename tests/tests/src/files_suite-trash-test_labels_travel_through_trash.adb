with Files.Controller.Testing;
with Files.Settings.Path_References.Testing;
with Files.Model.Jobs;
with Files_Suite.Listings;
with Files.Preference_Types;
with Files.Operation_Results;
with Files.Settings.Path_References;
with Files_Suite.Support.Guards;
separate (Files_Suite.Trash)
   procedure Test_Labels_Travel_Through_Trash (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Preference_Types.Color_Label;
      Settings   : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Photo      : constant String := Join (Root, "photo.txt");
      Trash_Home : constant String := Root & "_label_trash";
      Model      : Files.Model.Window_Model;
      Load       : Files.File_System.Directory_Load_Result;
      Step       : Files.Operation_Results.Operation_Result;
      Followed   : Boolean;
      --  Restores what the test changes, on failure too.
      Environment : Files_Suite.Support.Guards.Environment_Guard;

      function Mode (Background : Boolean) return String is
        (if Background then " (background)" else "");

      --  Bring the operation just started to its end and follow the moves
      --  it made: in a window as a frame does (Controller.Advance_Foreground_Job,
      --  which follows them itself), in process by hand.
      procedure Finish (Background : Boolean; What : String) is
      begin
         if Background then
            Assert (Files.Model.Jobs.Foreground_Job_Is_Active (Model), What & ": it runs in a helper");
            Finish_In_Window (Model, Settings);
            Assert (not Files.Controller.Testing.Follow_Path_Moves (Model, Settings, ""),
                    What & ": the window's step already followed the moves" & Mode (Background));
         else
            Files_Suite.Support.Assert_Equal (Step.Status, Files.Operation_Results.Operation_Success, What);
            Followed := Files.Controller.Testing.Follow_Path_Moves (Model, Settings, "");
            Assert (Followed, What & ": the moves change the settings");
         end if;
      end Finish;

      procedure Trash_Photo (Background : Boolean) is
      begin
         Load := Files_Suite.Listings.Load_Directory (Root, Settings);
         Files.Model.Initialize (Model, Root, Load.Items, Root);
         Files.Model.Jobs.Set_Background_Transfers (Model, True);
         Files.Model.Jobs.Set_Background_Transfers (Model, Background);
         Select_Name (Model, "photo.txt");
         Step := Operation_Commands.Delete_Selected (Model, Settings);
         Finish (Background, "moving the photo to the trash succeeds");
      end Trash_Photo;

      function Labeled_Anywhere return Boolean is
        (for some Entry_Label of Files.Settings.Path_References.Path_Labels (Settings) =>
           Entry_Label.Label = Files.Preference_Types.Purple);
   begin
      Files_Suite.Support.Guards.Save (Environment, "XDG_DATA_HOME");
      Files_Suite.Support.Guards.Save (Environment, "FILES_TRASH_BACKEND");
      Ada.Environment_Variables.Set ("FILES_TRASH_BACKEND", "xdg");
      Ada.Environment_Variables.Set ("XDG_DATA_HOME", Trash_Home);
      for Background in Boolean loop
         Reset_Root;
         Project_Tools.Files.Delete_Tree (Trash_Home);
         Settings := Files.Settings.Default_Settings;
         Write_Binary_File (Photo, "x");
         Files.Settings.Path_References.Testing.Set_Label (Settings, Photo, Files.Preference_Types.Purple);

         Trash_Photo (Background);
         Files_Suite.Support.Assert_Equal
           (Files.Settings.Path_References.Testing.Label_Of (Settings, Photo),
            Files.Preference_Types.No_Label,
            "the label went into the trash with the file" & Mode (Background) & ": the old path has no label");
         Assert (Labeled_Anywhere,
                 "the label went into the trash with the file" & Mode (Background) & ": the label is still stored");
         Write_Binary_File (Photo, "a new file at the old path");
         Files_Suite.Support.Assert_Equal
           (Files.Settings.Path_References.Testing.Label_Of (Settings, Photo),
            Files.Preference_Types.No_Label,
            "a new file at the old path inherits no label");
         Ada.Directories.Delete_File (Photo);

         Step := Operation_Commands.Undo_Last (Model, Settings);
         Finish (Background, "undoing the trash succeeds" & Mode (Background));
         Files_Suite.Support.Assert_Equal
           (Files.Settings.Path_References.Testing.Label_Of (Settings, Photo),
            Files.Preference_Types.Purple,
            "restoring brings the label back" & Mode (Background));

         Trash_Photo (Background);
         Step := Operation_Commands.Empty_Trash (Model, Settings);
         Finish (Background, "emptying the trash succeeds" & Mode (Background));
         Assert (not Labeled_Anywhere, "Empty Trash forgets the label" & Mode (Background));
      end loop;
      Project_Tools.Files.Delete_Tree (Trash_Home);
   end Test_Labels_Travel_Through_Trash;
