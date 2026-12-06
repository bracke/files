with Files.Refresh.Testing;
with Files.UI_Types;
with Files.Model.Recent;
with Files.Model.Filtering;
with Files_Suite.Listings;
with Files.Model.Jobs;
with Files.Input_Actions;
with Files_Suite.Interaction_Support;
with Files.Operation_Results;
with Files.Model.Context_Menu;
with Files.Settings.Path_References;
with Files_Suite.Support.Guards;
separate (Files_Suite.Refresh)
   procedure Test_Background_Refresh (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model : Files.Model.Window_Model;
      Step : Files.Operation_Results.Operation_Result;
      Load : Files.File_System.Directory_Load_Result;
      Routed : Files.Interaction.Interaction_Result;
      Fault_Name : constant String := "FILES_TEST_REFRESH_RESULT_INCONSISTENT";
      --  Restores what the test changes, on failure too.
      Environment : Files_Suite.Support.Guards.Environment_Guard;

      procedure Await_Refresh (Expected : Boolean) is
      begin
         Await_Refresh_Applied
           (Model, Settings, Expected, "only a matching changed snapshot replaces the visible listing");
      end Await_Refresh;

      procedure Await_Ready is
      begin
         Await_Refresh_Ready (Model, "the stale snapshot is ready before the view changes");
      end Await_Ready;
   begin
      Files_Suite.Support.Guards.Save (Environment, Fault_Name);
      Ada.Environment_Variables.Clear (Fault_Name);
      Reset_Root;
      Write_Binary_File (Join (Root, "alpha"), "alpha");
      Load := Files_Suite.Listings.Load_Directory (Root, Settings);
      Files.Model.Initialize (Model, Root, Load.Items, Root);
      Files.Model.Jobs.Set_Background_Transfers (Model, True);
      Files.Model.Set_Directory_Signature (Model, Files.File_System.Directory_State (Root));
      Select_Name (Model, "alpha");
      Write_Binary_File (Join (Root, "beta"), "beta");
      Step := Files.Operations.Refresh_If_Changed (Model, Settings);
      Files_Suite.Support.Assert_Equal
        (Step.Status,
         Files.Operation_Results.Operation_Success,
         "watch polling schedules a read while retaining the displayed items: status");
      Assert (Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Model)),
              "watch polling schedules a read while retaining the displayed items: read scheduled");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Item_Count (Model),
         1,
         "watch polling schedules a read while retaining the displayed items: items retained");
      Await_Refresh (True);
      Assert (Files.Model.Item_Count (Model) = 2 and then Files.Model.Selection.Selected_Name (Model) = "alpha",
              "a changed snapshot adds the new item and preserves selection");
      Step := Files.Operations.Refresh (Model, Settings);
      Await_Ready;
      Select_Name (Model, "beta");
      Await_Refresh (True);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Selected_Name (Model),
         "beta",
         "selection changes neither stale a directory read nor get overwritten by its old selection");
      Step := Files.Operations.Refresh (Model, Settings);
      Await_Ready;
      Files.Model.Selection.Toggle_Visible_Selection (Model, 1);
      Await_Refresh (True);
      Assert
        (Files.Model.Selection.Selected_Count (Model) = 2
         and then Files.Model.Selection.Selected_Name (Model) = "alpha",
         "a completed directory read preserves a newer multi-selection and its primary item");
      Write_Binary_File (Join (Root, "inconsistent"), "inconsistent");
      Ada.Environment_Variables.Set (Fault_Name, "1");
      Step := Files.Operations.Refresh_If_Changed (Model, Settings);
      Await_Ready;
      Ada.Environment_Variables.Clear (Fault_Name);
      Ada.Directories.Delete_File (Join (Root, "inconsistent"));
      Await_Refresh (False);
      Assert (Files.Model.Item_Count (Model) = 2
              and then Files.Model.Last_Error_Key (Model) = "error.directory.load",
              "an inconsistent helper outcome is rejected without replacing the listing");
      Files_Suite.Interaction_Support.Dispatch_Right_Click
        (Model, Settings, Files.Input_Actions.On_Main_View, Item_Index => 0,
         X => 0, Y => 0, Result => Routed);
      Assert
        (Files.Model.Context_Menu.Is_Open (Model),
         "the refresh recovery path opens the empty-area context menu");
      Files_Suite.Interaction_Support.Run_Menu_Command
        (Model, Settings, "", Files.Commands.Refresh_Directory_Command, Guikit.Input.No_Modifiers, Routed);
      Await_Refresh (True);
      Step := Files.Operations.Refresh_If_Changed (Model, Settings);
      Await_Refresh (False);

      Write_Binary_File (Join (Root, "gamma"), "gamma");
      Step := Files.Operations.Refresh_If_Changed (Model, Settings);
      Await_Ready;
      --  The scope chip turned while the read ran: what a read is for
      --  changed (typing in the filter does not: the window filters what
      --  it lists).
      Files.Model.Filtering.Set_Search_Scope (Model, Files.UI_Types.Search_Names);
      Await_Refresh (False);
      Assert (Files.Model.Item_Count (Model) = 2, "a completed old read cannot overwrite a later model edit");
      Files.Model.Filtering.Set_Search_Scope (Model, Files.UI_Types.Filter_Here);
      Step := Files.Operations.Refresh_If_Changed (Model, Settings);
      Await_Refresh (True);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Item_Count (Model),
         3,
         "the next matching read includes the new file");

      Write_Binary_File (Join (Root, ".hidden"), "hidden");
      Step := Files.Operations.Refresh (Model, Settings);
      Await_Ready;
      Settings.Show_Hidden_Files := True;
      Await_Refresh (False);
      Step := Files.Operations.Refresh (Model, Settings);
      Await_Refresh (True);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Item_Count (Model),
         4,
         "settings changes reject old snapshots and apply a fresh read");
      Files.Model.Set_Error (Model, "error.trash.restore_exists");
      Step := Files.Operations.Refresh (Model, Settings);
      Await_Refresh (True);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Last_Error_Key (Model),
         "error.trash.restore_exists",
         "a successful refresh preserves a mutation recovery error");

      --  Clearing an error that is already clear (Ctrl+F, Copy Path) or
      --  setting the one already shown is not a new listing context: a read
      --  in flight survives it.
      Files.Model.Set_Error (Model, "");
      declare
         Listing : constant Natural := Files.Model.Listing_Revision (Model);
      begin
         Files.Model.Set_Error (Model, "");
         Files_Suite.Support.Assert_Equal
           (Files.Model.Listing_Revision (Model), Listing, "clearing a clear error keeps the listing revision");
         Files.Model.Set_Error (Model, "error.trash.restore_exists");
         Assert (Files.Model.Listing_Revision (Model) /= Listing, "a new error moves the listing revision");
      end;
      declare
         Listing : constant Natural := Files.Model.Listing_Revision (Model);
      begin
         Files.Model.Set_Error (Model, "error.trash.restore_exists");
         Files_Suite.Support.Assert_Equal
           (Files.Model.Listing_Revision (Model), Listing, "setting the error already shown keeps it");
      end;
      Files.Model.Set_Error (Model, "");

      Ada.Directories.Create_Directory (Join (Root, "other"));
      Step := Files.Operations.Refresh (Model, Settings);
      Await_Ready;
      Load := Files_Suite.Listings.Load_Directory (Join (Root, "other"), Settings);
      Files.Model.Navigate_To (Model, Join (Root, "other"), Load.Items);
      Await_Refresh (False);
      Assert (Files.Model.Item_Count (Model) = 0
              and then Files.Model.Current_Path (Model) = Join (Root, "other"),
              "navigation prevents an old directory snapshot from replacing the new view");
      Files.Settings.Path_References.Note_Recent (Settings, Join (Root, "alpha"));
      Files.Model.Navigate_Recent (Model, Files.Items.Item_Vectors.Empty_Vector);
      Files.Interaction.Handle_Key
        (Model, Settings, "", Guikit.Input.Key_F5, Result => Routed);
      Await_Refresh (True);
      Assert (Files.Model.Recent.In_Recent_View (Model) and then Files.Model.Item_Count (Model) = 1,
              "explicit Recent refresh also loads its items in a helper");

      --  The rule a finished read is held to (Answers_View), one difference
      --  at a time: the view it was of, as it was asked, answers; another
      --  folder, the other kind of view, a moved listing, other listing
      --  settings or a search the window no longer shows do not.
      declare
         Here     : constant String := Files.Model.Current_Path (Model);
         Revision : constant Natural := Files.Model.Listing_Revision (Model);
         Hidden   : Files.Settings.Settings_Model := Settings;
      begin
         Hidden.Show_Hidden_Files := not Settings.Show_Hidden_Files;
         Assert (Files.Refresh.Testing.Answers_View
                   (Model, Settings, Here, True, Revision, Settings, Files.UI_Types.Filter_Here, ""),
                 "a read of the view as it was asked answers it");
         Assert (not Files.Refresh.Testing.Answers_View
                   (Model, Settings, Join (Root, "other"), True, Revision, Settings, Files.UI_Types.Filter_Here, ""),
                 "a read of another folder does not");
         Assert (not Files.Refresh.Testing.Answers_View
                   (Model, Settings, Here, False, Revision, Settings, Files.UI_Types.Filter_Here, ""),
                 "a folder read does not answer the Recent view");
         Assert (not Files.Refresh.Testing.Answers_View
                   (Model, Settings, Here, True, Revision + 1, Settings, Files.UI_Types.Filter_Here, ""),
                 "a read asked before the listing moved does not");
         Assert (not Files.Refresh.Testing.Answers_View
                   (Model, Settings, Here, True, Revision, Hidden, Files.UI_Types.Filter_Here, ""),
                 "a read with other listing settings does not");
         Assert (not Files.Refresh.Testing.Answers_View
                   (Model, Settings, Here, True, Revision, Settings, Files.UI_Types.Search_Names, "q"),
                 "a search the window does not show does not");
      end;
   exception
      when others =>
         Files.Refresh.Cancel (Model);
         raise;
   end Test_Background_Refresh;
