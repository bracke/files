with Ada.Environment_Variables;
with Files.Commands;
with Files.Commands.Status;
with Files.Controller;
with Files.Controller.Operation_Commands;
with Files.Items;
with Files.Model.Filtering;
with Files.Model.Jobs;
with Files.Operation_Results;
with Files.Preference_Types;
with Files.Refresh.Testing;
with Files.Rendering;
with Files.Rendering.Hit;
with Files.Rendering.Layouts.Details;
with Files.UI_Types;
with Files_Suite.Support.Guards;
with Files_Suite.Support.Models;
with Guikit.Layout;

separate (Files_Suite.Search)
   --  A search in a window: the results come as they are found, sorted in,
   --  the selection on its file; no modal job runs meanwhile. The bottom bar
   --  says so and has the button that stops it, as Escape does. Stopped, the
   --  results stay with a notice, and an operation among them reads again
   --  only them, the renamed one under its new name.
   procedure Test_Search_Shows_What_It_Finds (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings    : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Environment : Files_Suite.Support.Guards.Environment_Guard;
      Model       : aliased Files.Model.Window_Model;
      Result      : Files.Operation_Results.Operation_Result;
      Sub         : constant String := Join (Root, "sub");
      Changed     : Boolean;

      function Loaded (Name : String) return Files.Items.Directory_Item is
        (Files.File_System.Load_Item (Join (Sub, Name), Files.Settings.Classification_Of (Settings)).Item);

      function Shown (Name : String) return Boolean is
        (Files.Model.Visible_Index_Of (Model, Join (Sub, Name)) /= 0);

      function Snapshot return Files.Rendering.View_Snapshot is
        (Files.Rendering.Build_Snapshot (Model, Settings));

      --  What a click in the middle of the field right in the bottom bar does.
      function Field_Command return Files.Commands.Command_Id is
         Snap   : constant Files.Rendering.View_Snapshot := Snapshot;
         Bottom : constant Guikit.Layout.Bottom_Bar_Layout :=
           Files.Rendering.Layouts.Calculate_Bottom_Bar_Layout (1400, Snap.Sort_Field, 20);
      begin
         return Files.Rendering.Hit.Bottom_Bar_Command_At
           (Bottom.Info_X + Bottom.Info_Width - 10, 790, 1400, 800, Snap.Sort_Field,
            Files.Rendering.Layouts.Free_Space_Label_Width (Snap, 20), 20, Searching => Snap.Searching);
      end Field_Command;

      procedure Start (Scope : Files.UI_Types.Tree_Search_Scope) is
      begin
         Files.Model.Filtering.Set_Filter (Model, "foo");
         Result := Files.Controller.Operation_Commands.Run_Search (Model, Settings, Scope);
         Files_Suite.Support.Assert_Equal
           (Result.Status, Files.Operation_Results.Operation_Success, "the search starts");
      end Start;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Sub);
      Write_File (Join (Sub, "a foo.txt"), "text");
      Write_File (Join (Sub, "b foo.txt"), "text");
      Write_File (Join (Sub, "c foo.txt"), "text");
      Files_Suite.Support.Models.Open_Folder (Model, Root, Settings, Home => Root);

      Files_Suite.Support.Guards.Save (Environment, "FILES_TEST_STALL_READS");
      Ada.Environment_Variables.Set ("FILES_TEST_STALL_READS", "1");
      Start (Files.UI_Types.Search_Names);
      Assert (not Files.Model.Jobs.Foreground_Job_Is_Active (Model), "no dialog covers the window");
      Assert (Files.Model.Filtering.Search_Is_Running (Model) and then Files.Model.Item_Count (Model) = 0,
              "the view turns to the results at once, none yet");
      Assert (not Snapshot.Filter_Finds_Nothing, "nothing found yet is not nothing found");
      Files_Suite.Support.Assert_Equal
        (Field_Command, Files.Commands.Stop_Search_Command, "the bottom bar has the button that stops it");

      Files.Refresh.Testing.Publish_Batch (Model, 1, [Loaded ("c foo.txt")]);
      Changed := Files.Refresh.Advance (Model, Settings);
      Assert (Changed and then Shown ("c foo.txt"), "what is found shows while the search goes on");
      Files.Model.Selection.Select_Visible (Model, 1);
      Files.Refresh.Testing.Publish_Batch (Model, 2, [Loaded ("b foo.txt")]);
      Files.Refresh.Testing.Publish_Batch (Model, 3, [Loaded ("a foo.txt")]);
      Changed := Files.Refresh.Advance (Model, Settings);
      Assert (Changed and then Files.Model.Item_Count (Model) = 3, "all there are is added in one step");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Visible_Index_Of (Model, Join (Sub, "a foo.txt")), 1, "sorted in");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Selected_Name (Model), "c foo.txt", "the selection stays on its file");
      Changed := Files.Refresh.Advance (Model, Settings);
      Assert (not Changed and then Files.Model.Filtering.Search_Is_Running (Model), "and the search goes on");
      Files_Suite.Support.Assert_Equal
        (To_String (Snapshot.Items (1).Folder), Join (Ada.Directories.Simple_Name (Root), "sub"),
         "a result says which folder it is in");
      declare
         Details : Files.Rendering.View_Snapshot := Snapshot;
      begin
         Details.View_Mode := Files.Preference_Types.Details;
         Assert
           (Files.Rendering.Layouts.Details.Details_Header_Geometry
              (Details, Files.Rendering.Layouts.Calculate_Layout (Details, 1400, 800, 20), 20).Folder.Visible,
            "in a column of a Details list");
      end;

      --  Escape stops it; what it found stays.
      Files_Suite.Support.Models.Run_Command (Files.Commands.Close_Overlay_Command, Model);
      Assert (not Files.Model.Filtering.Search_Is_Running (Model)
              and then Files.Model.Filtering.Search_Results_Are_Active (Model)
              and then Files.Model.Item_Count (Model) = 3, "Escape ends the search and keeps what it found");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Last_Error_Key (Model), "search.stopped", "with a notice");
      Assert (not Files.Commands.Status.Is_Enabled (Files.Commands.Stop_Search_Command, Model),
              "there is nothing left to stop");
      Assert (Field_Command /= Files.Commands.Stop_Search_Command, "nor has the bottom bar the button any more");
      Ada.Environment_Variables.Clear ("FILES_TEST_STALL_READS");

      --  Read again, the results are only what was shown, as it is now.
      Write_File (Join (Sub, "d foo.txt"), "not found by the stopped search");
      Ada.Directories.Delete_File (Join (Sub, "a foo.txt"));
      Result := Files.Refresh.Start (Model, Settings, Force => True, Search_Again => True);
      Await_Replaced (Model, Settings, "the results read again");
      Assert (Shown ("b foo.txt") and then Shown ("c foo.txt")
              and then not Shown ("a foo.txt") and then not Shown ("d foo.txt"),
              "a stopped search is not run again: only its results are read");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Last_Error_Key (Model), "search.stopped", "the notice stays");
      Files.Model.Selection.Select_Visible (Model, 1);
      Result := Complete_Operation (Model, Settings, Operation_Commands.Duplicate_Selected (Model, Settings));
      Files_Suite.Support.Assert_Equal
        (Result.Status, Files.Operation_Results.Operation_Success, "a result is duplicated");
      Await_View (Model, Settings);
      Files_Suite.Support.Assert_Equal (Files.Model.Item_Count (Model), 3, "the copy joins the results");
      Assert (Shown ("b foo.txt") and then Shown ("c foo.txt"), "and they stay");

      --  Run to its end, the search shows everything, with no notice.
      Start (Files.UI_Types.Search_Names);
      Result := Complete_Operation (Model, Settings, Result);
      Files_Suite.Support.Assert_Equal (Files.Model.Last_Error_Key (Model), "", "a whole search has no notice");
      Assert (Shown ("d foo.txt") and then not Files.Model.Filtering.Search_Was_Stopped (Model),
              "and finds what the stopped one had not");

      --  Contents are not all read again after an operation among the results.
      Search_In_Background (Model, Settings, "text", Files.UI_Types.Search_Contents);
      Files_Suite.Support.Assert_Equal (Files.Model.Item_Count (Model), 3, "each file with the word is found");
      Write_File (Join (Sub, "late.txt"), "text");
      Assert (Files.Model.Selection.Select_By_Path (Model, Join (Sub, "b foo.txt")), "one is chosen");
      Result := Complete_Operation (Model, Settings, Operation_Commands.Delete_Selected_Permanently (Model, Settings));
      Await_View (Model, Settings);
      Assert (not Shown ("b foo.txt") and then Shown ("c foo.txt") and then not Shown ("late.txt")
              and then Files.Model.Item_Count (Model) = 2,
              "the results shown are read again, not searched for");
      Assert ((for all Item of Snapshot.Items => Item.Found.Number = 1), "and still say where the word is");
      Files_Suite.Support.Assert_Equal (Files.Model.Last_Error_Key (Model), "", "with no notice");
   end Test_Search_Shows_What_It_Finds;
