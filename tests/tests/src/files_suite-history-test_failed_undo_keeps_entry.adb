with Files.Model.Jobs;
with Files.File_System.Permissions.Testing;
with Files.Operations.Metadata.Testing;
with Files_Suite.Listings;
with Files.Operation_Results;
separate (Files_Suite.History)
   procedure Test_Failed_Undo_Keeps_Entry (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Target   : constant String := Join (Root, "vanishing.txt");
      Load     : Files.File_System.Directory_Load_Result;
      Model    : Files.Model.Window_Model;
      Result   : Files.Operation_Results.Operation_Result;
   begin
      if not Files.File_System.Permissions.Supports_Permissions then
         Files_Suite.Support.Skip ("Test_Failed_Undo_Keeps_Entry", "this host has no POSIX permissions to set");
         return;
      end if;

      Reset_Root;
      Write_File (Target, "mode me");
      Assert
        (Files.File_System.Permissions.Testing.Set_Permissions (Target, 8#644#).Success,
         "baseline chmod to 0644 succeeds");

      Load := Files_Suite.Listings.Load_Directory (Root, Settings);
      Files.Model.Initialize (Model, Root, Load.Items, Root);
      Files.Model.Jobs.Set_Background_Transfers (Model, True);
      Select_Name (Model, "vanishing.txt");

      Result := Files.Operations.Metadata.Testing.Set_Permissions_For (Model, 8#600#, Settings);
      Files_Suite.Support.Assert_Equal
        (Result.Status,
         Files.Operation_Results.Operation_Success,
         "set-permissions operation succeeds");
      Assert (Files.Model.History.Undo_Available (Model), "chmod records an undo entry");

      --  Delete the file so its restoring chmod cannot apply: the reverse now
      --  fails. Before the fix the popped entry was pushed onto neither stack
      --  and the operation silently vanished from history.
      Ada.Directories.Delete_File (Target);

      Result := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings));
      Files_Suite.Support.Assert_Equal
        (Result.Status,
         Files.Operation_Results.Operation_Failed,
         "undo reports failure when the reverse cannot be applied");
      Assert
        (Files.Model.History.Undo_Available (Model),
         "a failed undo keeps its entry on the undo stack instead of dropping it");
      Assert
        (not Files.Model.History.Redo_Available (Model),
         "a failed undo does not leak the entry onto the redo stack");
   end Test_Failed_Undo_Keeps_Entry;
