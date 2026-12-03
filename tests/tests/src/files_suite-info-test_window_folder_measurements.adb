with Files.Controller.Testing;
with Files_Suite.Listings;
with Files.Model.Jobs;
with Files.Operation_Results;
with Files_Suite.Support.Guards;
with Files_Suite.Support.Timing;
separate (Files_Suite.Info)
   procedure Test_Window_Folder_Measurements (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model, Other : Files.Model.Window_Model;
      Load : Files.File_System.Directory_Load_Result;
      Step : Files.Operation_Results.Operation_Result;
      pragma Unreferenced (Step);
      Before : Instant;
      Folder : constant String := Join (Root, "folder");
      Marker : constant String := Join (Root, "size-started");
      Started : Unbounded_String;
      File : Ada.Text_IO.File_Type;
      Empty : Files.Jobs.Process.Session;
      Finished, Cancelled : Boolean;
      procedure Restore is
      begin
         Files.Controller.Testing.Cancel_Folder_Scan (Model);
         Files.Controller.Testing.Cancel_Folder_Scan (Other);
      end Restore;
      --  Restores what the test changes, on failure too.
      Environment : Files_Suite.Support.Guards.Environment_Guard;
   begin
      Files_Suite.Support.Guards.Save (Environment, "FILES_TEST_STALL_FOLDER_SIZES");
      Reset_Root;
      Ada.Directories.Create_Path (Folder);
      Write_Binary_File (Join (Folder, "data"), "one");
      Write_Binary_File (Join (Root, "ordinary.txt"), "ordinary");
      Load := Files_Suite.Listings.Load_Directory (Root, Settings);
      Files.Model.Initialize (Model, Root, Load.Items, Root);
      Files.Model.Initialize (Other, Root, Load.Items, Root);
      Select_Name (Model, "folder");
      Select_Name (Other, "ordinary.txt");
      Ada.Environment_Variables.Set ("FILES_TEST_STALL_FOLDER_SIZES", Marker);
      Files.Application.Window_Polls.Update_Folder_Size (Model);
      for Attempt in Files_Suite.Support.Timing.Polling loop
         exit when Ada.Directories.Exists (Marker);
      end loop;
      Assert (Ada.Directories.Exists (Marker), "the first window's size helper reaches stalled reads");
      Ada.Text_IO.Open (File, Ada.Text_IO.In_File, Marker);
      Started := To_Unbounded_String (Join (Ada.Text_IO.Get_Line (File), "started"));
      Ada.Text_IO.Close (File);
      Before := Now;
      for Frame in 1 .. 50 loop
         Files.Application.Window_Polls.Update_Folder_Size (Other);
         Files.Application.Window_Polls.Poll_Folder_Sizes (Other);
         Files.Application.Window_Polls.Update_Folder_Size (Model);
         Files.Application.Window_Polls.Poll_Folder_Sizes (Model);
      end loop;
      Assert_Within (Before, Prompt_Limit, "polling both windows never waits for the stalled scan");
      Assert (Files.Model.Testing.Folder_Scan_Is_Active (Model) and then Ada.Directories.Exists (To_String (Started)),
              "input and cancellation in another window cannot terminate or restart a stalled scan");
      Ada.Environment_Variables.Clear ("FILES_TEST_STALL_FOLDER_SIZES");
      Select_Name (Other, "folder");
      Files.Application.Window_Polls.Update_Folder_Size (Other);
      for Attempt in Files_Suite.Support.Timing.Polling loop
         Files.Application.Window_Polls.Poll_Folder_Sizes (Other);
         exit when not Files.Model.Testing.Folder_Scan_Is_Active (Other);
      end loop;
      Assert (Files.Model.Folder_Sizes.Value (Other, Folder).Total_Bytes = 3
              and then Files.Model.Testing.Folder_Scan_Is_Active (Model),
              "a surviving window measures normally while another window's scan remains stalled");
      Write_Binary_File (Join (Folder, "data"), "longer contents");
      Step := Files.Operations.Refresh (Other, Settings);
      Assert
        (not Files.Model.Folder_Sizes.Cached_For (Other, Folder),
         "a successful refresh discards stale totals");
      Files.Application.Window_Polls.Update_Folder_Size (Other);
      for Attempt in Files_Suite.Support.Timing.Polling loop
         Files.Application.Window_Polls.Poll_Folder_Sizes (Other);
         exit when not Files.Model.Testing.Folder_Scan_Is_Active (Other);
      end loop;
      Files_Suite.Support.Assert_Equal
        (Files.Model.Folder_Sizes.Value (Other, Folder).Total_Bytes,
         15,
         "refresh remeasures descendant changes even when parent entries were unchanged");
      Files.Controller.Testing.Cancel_Folder_Scan (Model);
      for Attempt in Files_Suite.Support.Timing.Polling loop
         Files.Jobs.Process.Poll (Empty, Finished, Cancelled);
         exit when not Ada.Directories.Exists (To_String (Started));
      end loop;
      Assert (not Ada.Directories.Exists (To_String (Started))
              and then Files.Model.Folder_Sizes.Value (Other, Folder).Total_Bytes = 15,
              "closing the stalled window terminates only its measurement and preserves the other's cache");
      Files.Model.Jobs.Set_Background_Transfers (Other, True);
      Step := Files.Operations.Refresh (Other, Settings);
      Files.Application.Window_Polls.Update_Folder_Size (Other);
      Files.Application.Window_Polls.Poll_Folder_Sizes (Other);
      Assert (Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Other))
              and then not Files.Model.Testing.Folder_Scan_Is_Active (Other),
              "size results cannot invalidate a pending listing request by changing its captured revision");
      Await_Scheduled_Read (Other, Settings, "window folder measurements");
      Assert (not Files.Model.Folder_Sizes.Cached_For (Other, Folder),
              "a completed background refresh also invalidates the prior size");
      Files.Application.Window_Polls.Update_Folder_Size (Other);
      for Attempt in Files_Suite.Support.Timing.Polling loop
         Files.Application.Window_Polls.Poll_Folder_Sizes (Other);
         exit when not Files.Model.Testing.Folder_Scan_Is_Active (Other);
      end loop;
      Files_Suite.Support.Assert_Equal
        (Files.Model.Folder_Sizes.Value (Other, Folder).Total_Bytes,
         15,
         "measurement resumes normally after the asynchronous listing was applied");
      Restore;
   exception
      when others => Restore; raise;
   end Test_Window_Folder_Measurements;
