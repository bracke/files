with Files.Operations.Undo_Recording.Testing;
with Files.Model.Jobs;
with Files_Suite.Listings;
with Files.Operation_Results;
with Files_Suite.Support.Models;
separate (Files_Suite.History)
   procedure Test_Chained_Rename_Undo (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      A        : constant String := Join (Root, "a.txt");
      B        : constant String := Join (Root, "b.txt");
      C        : constant String := Join (Root, "c.txt");
      Model    : Files.Model.Window_Model;
      Load     : Files.File_System.Directory_Load_Result;
      Step     : Files.Operation_Results.Operation_Result;
   begin
      Reset_Root;
      Write_Binary_File (A, "A");
      Write_Binary_File (B, "B");
      Assert (Files.File_System.Rename_Item (B, C).Success and then Files.File_System.Rename_Item (A, B).Success,
              "rename b to c, then a to b");
      Load := Files_Suite.Listings.Load_Directory (Root, Settings);
      Files.Model.Initialize (Model, Root, Load.Items, Root);
      Files.Model.Jobs.Set_Background_Transfers (Model, True);
      Files.Operations.Undo_Recording.Testing.Record_Undo
        (Model, Files.Undo.History.Undo_Rename,
         Files_Suite.Support.Models.Undo_Items
           (From => [To_Unbounded_String (C), To_Unbounded_String (B)],
            To   => [To_Unbounded_String (B), To_Unbounded_String (A)]));
      Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings));
      Files_Suite.Support.Assert_Equal
        (Step.Status,
         Files.Operation_Results.Operation_Success,
         "one Undo reverses the chained batch");
      Files_Suite.Support.Assert_Equal (Project_Tools.Files.Read_Raw_File (A), "A", "both renames are undone: a");
      Files_Suite.Support.Assert_Equal (Project_Tools.Files.Read_Raw_File (B), "B", "both renames are undone: b");
      Assert (not Path_Exists (C), "both renames are undone: c is gone");
      Step := Complete_Operation (Model, Settings, Operation_Commands.Redo_Last (Model, Settings));
      Files_Suite.Support.Assert_Equal
        (Step.Status, Files.Operation_Results.Operation_Success, "Redo replays the batch in its own order: status");
      Files_Suite.Support.Assert_Equal
        (Project_Tools.Files.Read_Raw_File (C), "B", "Redo replays the batch in its own order: c");
      Files_Suite.Support.Assert_Equal
        (Project_Tools.Files.Read_Raw_File (B), "A", "Redo replays the batch in its own order: b");
   end Test_Chained_Rename_Undo;
