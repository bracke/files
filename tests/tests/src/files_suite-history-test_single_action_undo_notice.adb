with Ada.Exceptions;
with Files.Model.Jobs;
with Files.Operations.Archives;
with Files.Operations.Editing;
with Files.Operations.History.Testing;
with Files.Operations.Metadata;
with Files.Operations.Undo_Recording.Testing;
with Files_Suite.Listings;
with Files_Suite.Support.Guards;
with Files_Suite.Support.Models;
separate (Files_Suite.History)
   --  An action of one entry whose Undo record keeps nothing -- as when
   --  something else touched what it made before it was verified -- still
   --  stands, without Undo, and says so ("undo.unavailable") as a batch
   --  does: a rename and a permission change, which the window runs, and a
   --  compress, which runs on the operation helper (its record refused in
   --  the helper through the environment it inherits).
   procedure Test_Single_Action_Undo_Notice (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings    : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model       : Files.Model.Window_Model;
      Step        : Files.Operation_Results.Operation_Result;
      Environment : Files_Suite.Support.Guards.Environment_Guard;

      --  A fresh folder holding Name, selected, with background transfers
      --  on as in the window and no history.
      procedure Prepare (Name : String) is
         Load : Files.File_System.Directory_Load_Result;
      begin
         Reset_Root;
         Write_File (Join (Root, Name), "bytes");
         Load := Files_Suite.Listings.Load_Directory (Root, Settings);
         Files.Model.Initialize (Model, Root, Load.Items, Root);
         Files.Model.Jobs.Set_Background_Transfers (Model, True);
         Files.Operations.History.Testing.Clear_Undo (Model);
         Select_Name (Model, Name);
      end Prepare;

      procedure Assert_Said (What : String) is
      begin
         Assert (Step.Status = Files.Operation_Results.Operation_Success, What & " still succeeds");
         Assert (not Files.Model.History.Undo_Available (Model), What & " leaves no Undo");
         Assert (Files.Model.Last_Error_Key (Model) = "undo.unavailable",
                 What & " says its Undo is missing: " & Files.Model.Last_Error_Key (Model));
      end Assert_Said;

      procedure Cleanup is
      begin
         Files.Operations.Undo_Recording.Testing.Refuse_Records (False);
         Ada.Environment_Variables.Clear ("FILES_TEST_REFUSE_CREATION_MATCHES");
      end Cleanup;
   begin
      Files_Suite.Support.Guards.Save (Environment, "FILES_TEST_REFUSE_CREATION_MATCHES");

      --  A rename.
      Prepare ("original");
      Files.Operations.Undo_Recording.Testing.Refuse_Records (True);
      Files_Suite.Support.Models.Run_Command (Files.Commands.Rename_Selected_Items_Command, Model);
      Files.Model.Rename.Set_Text (Model, "renamed");
      Step := Files.Operations.Editing.Commit_Rename (Model, Settings);
      Await_View (Model, Settings);
      Files.Operations.Undo_Recording.Testing.Refuse_Records (False);
      Assert (Ada.Directories.Exists (Join (Root, "renamed")), "the rename stands");
      Assert_Said ("a rename whose Undo is not recorded");

      --  A permission change, where the host has permissions to change.
      if Files.File_System.Permissions.Supports_Permissions then
         Prepare ("guarded");
         Files.Operations.Undo_Recording.Testing.Refuse_Records (True);
         Step := Files.Operations.Metadata.Toggle_Permission_Bit (Model, 8, Settings);
         Await_View (Model, Settings);
         Files.Operations.Undo_Recording.Testing.Refuse_Records (False);
         Assert_Said ("a permission change whose Undo is not recorded");
      end if;

      --  A compress, on the helper.
      Prepare ("packed.txt");
      Ada.Environment_Variables.Set ("FILES_TEST_REFUSE_CREATION_MATCHES", "1");
      Step := Complete_Operation
        (Model, Settings,
         Operation_Commands.Compress_Selected (Model, Settings, Files.Operations.Archives.Zip_Archive));
      Ada.Environment_Variables.Clear ("FILES_TEST_REFUSE_CREATION_MATCHES");
      Await_View (Model, Settings);
      Assert (Ada.Directories.Exists (Join (Root, "packed.zip")), "the helper's archive stands");
      Assert_Said ("a compress whose Undo the helper could not record");
   exception
      when Failure : others =>
         Cleanup;
         Ada.Exceptions.Reraise_Occurrence (Failure);
   end Test_Single_Action_Undo_Notice;
