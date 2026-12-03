with Files.Model.Jobs;
with Files.Operations.Metadata.Testing;
with Files.Operations.Metadata;
with Files_Suite.Listings;
with Files.Operation_Results;
with Files.File_System.Permissions;
with Hostkit.Metadata;
separate (Files_Suite.History)
   procedure Test_Redo_Set_Ownership_Identity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Types.Account_Id;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Target   : constant String := Join (Root, "redo-owner.txt");
      Load     : Files.File_System.Directory_Load_Result;
      Model    : Files.Model.Window_Model;
      Result   : Files.Operation_Results.Operation_Result;
      Uid, Gid : Files.Types.Account_Id := 0;
      Avail    : Boolean := False;
   begin
      if not Files.File_System.Permissions.Supports_Ownership then
         Files_Suite.Support.Skip
           ("Test_Redo_Set_Ownership_Identity", "this host has no POSIX owner and group to change");
         return;
      end if;

      Reset_Root;
      Write_File (Target, "own me");
      Hostkit.Metadata.File_Ownership (Target, Uid, Gid, Avail);
      Assert (Avail, "ownership of the temp file is readable");

      Load := Files_Suite.Listings.Load_Directory (Root, Settings);
      Files.Model.Initialize (Model, Root, Load.Items, Root);
      Files.Model.Jobs.Set_Background_Transfers (Model, True);
      Select_Name (Model, "redo-owner.txt");

      --  An identity chown to the file's own uid/gid is permitted without root
      --  and exercises the undo/redo ownership plumbing.
      Result := Files.Operations.Metadata.Testing.Set_Ownership_For (Model, Uid, Gid, Settings);
      Files_Suite.Support.Assert_Equal (Result.Status, Files.Operation_Results.Operation_Success,
                                        "identity chown succeeds");
      Assert
        (Files.Model.Testing.Undo_Kind_Of (Model) = Files.Undo.History.Undo_Set_Ownership,
         "set-ownership records an ownership undo");

      Result := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings));
      Files_Suite.Support.Assert_Equal (Result.Status, Files.Operation_Results.Operation_Success,
                                        "undo of chown succeeds");
      Assert (Files.Model.History.Redo_Available (Model), "chown is redoable");

      Result := Complete_Operation (Model, Settings, Operation_Commands.Redo_Last (Model, Settings));
      Files_Suite.Support.Assert_Equal (Result.Status, Files.Operation_Results.Operation_Success,
                                        "redo of chown succeeds");
      Assert (not Files.Model.History.Redo_Available (Model), "the redo stack empties after re-applying chown");

      declare
         New_Uid, New_Gid : Files.Types.Account_Id := 0;
         Now_Avail        : Boolean := False;
      begin
         Hostkit.Metadata.File_Ownership (Target, New_Uid, New_Gid, Now_Avail);
         Assert (Now_Avail, "ownership is unchanged after identity chown undo and redo: ownership readable");
         Assert (New_Uid = Uid, "ownership is unchanged after identity chown undo and redo: uid");
         Assert (New_Gid = Gid, "ownership is unchanged after identity chown undo and redo: gid");
      end;
   end Test_Redo_Set_Ownership_Identity;
