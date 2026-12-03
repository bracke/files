with Files_Suite.Support.Models;
with Files.Model.Jobs;
with Files.Operations.Paste.Testing;
with Files.Operations.Paste;
with Files.File_System_Types;
with Files_Suite.Listings;
with Files.Operation_Results;
with Files_Suite.Support.Guards;
separate (Files_Suite.History)
   procedure Test_Undo_Paste_Replace (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings    : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Trash_Home  : constant String := Root & "_replace_xdg";
      --  Restores what the test changes, on failure too.
      Environment : Files_Suite.Support.Guards.Environment_Guard;

      --  The first three bytes of Path: what Write_File wrote, without its line end.
      function Head (Path : String) return String is
         Text : constant String := Project_Tools.Files.Read_Raw_File (Path);
      begin
         return Text (Text'First .. Natural'Min (Text'Last, Text'First + 2));
      end Head;
   begin
      Files_Suite.Support.Guards.Save (Environment, "XDG_DATA_HOME");
      Files_Suite.Support.Guards.Save (Environment, "HOME");
      Files_Suite.Support.Guards.Save (Environment, "FILES_TRASH_BACKEND");
      Reset_Root;
      Project_Tools.Files.Delete_Tree (Trash_Home);
      --  Sandbox the trash so Import_Replacing can trash the overwritten
      --  original into a scratch location and the undo can restore it from there.
      Ada.Environment_Variables.Set ("XDG_DATA_HOME", Trash_Home);
      Ada.Environment_Variables.Set ("HOME", Trash_Home);
      Ada.Environment_Variables.Set ("FILES_TRASH_BACKEND", "xdg");

      --  Copy-replace: the destination holds "old"; pasting "new" over it overwrites
      --  the file, and undo must bring "old" back (not merely delete the pasted copy).
      declare
         Src_Dir  : constant String := Join (Root, "rep-copy-src");
         Dest_Dir : constant String := Join (Root, "rep-copy-dest");
         Source   : constant String := Join (Src_Dir, "report.txt");
         Dest     : constant String := Join (Dest_Dir, "report.txt");
         Actions  : Files.Paste.Resolved_Action_Vectors.Vector;
         Load     : Files.File_System.Directory_Load_Result;
         Model    : aliased Files.Model.Window_Model;
         Paste    : Files_Suite.Support.Guards.Paste_Guard (Model'Access);
         pragma Unreferenced (Paste);
         Step     : Files.Operation_Results.Operation_Result;
      begin
         Ada.Directories.Create_Path (Src_Dir);
         Ada.Directories.Create_Path (Dest_Dir);
         Write_File (Source, "new");
         Write_File (Dest, "old");
         Actions.Append
           (Files.Paste.Resolved_Action'
              (Source_Path => To_Unbounded_String (Source),
               Dest_Path   => To_Unbounded_String (Dest),
               Skip        => False,
               Replaced    => True));

         Load := Files_Suite.Listings.Load_Directory (Dest_Dir, Settings);
         Files.Model.Initialize (Model, Dest_Dir, Load.Items, Root);
         Files.Model.Jobs.Set_Background_Transfers (Model, True);
         Files.Operations.Paste.Testing.Begin_Paste_Execution (Model, Actions, Files.File_System_Types.Drop_Copy);
         Step := Files_Suite.Support.Models.Finish_Paste (Model, Settings);
         Files_Suite.Support.Assert_Equal
           (Step.Status, Files.Operation_Results.Operation_Success, "the copy-replace paste succeeds");
         Assert (not Files.Model.Jobs.Foreground_Job_Is_Active (Model), "the copy-replace paste finalizes");
         Files_Suite.Support.Assert_Equal
           (Head (Dest),
            "new",
            "the copy-replace overwrites the destination with the pasted content");

         Step := Complete_Operation
                       (Model, Settings, Operation_Commands.Undo_Last (Model, Settings));
         Files_Suite.Support.Assert_Equal
           (Step.Status, Files.Operation_Results.Operation_Success, "undo of a copy-replace succeeds");
         Assert
           (Ada.Directories.Exists (Dest)
              and then Head (Dest) = "old",
            "undo of a copy-replace restores the overwritten original at the destination");
         Assert
           (not Files.Model.History.Redo_Available (Model),
            "a copy paste that replaced an existing file is not redoable");
      end;

      --  Move-replace: same overwrite, but the source is relocated. Undo must both
      --  return the source and restore the overwritten original at the destination.
      declare
         Src_Dir  : constant String := Join (Root, "rep-move-src");
         Dest_Dir : constant String := Join (Root, "rep-move-dest");
         Source   : constant String := Join (Src_Dir, "report.txt");
         Dest     : constant String := Join (Dest_Dir, "report.txt");
         Actions  : Files.Paste.Resolved_Action_Vectors.Vector;
         Load     : Files.File_System.Directory_Load_Result;
         Model    : aliased Files.Model.Window_Model;
         Paste    : Files_Suite.Support.Guards.Paste_Guard (Model'Access);
         pragma Unreferenced (Paste);
         Step     : Files.Operation_Results.Operation_Result;
      begin
         Ada.Directories.Create_Path (Src_Dir);
         Ada.Directories.Create_Path (Dest_Dir);
         Write_File (Source, "new");
         Write_File (Dest, "old");
         Actions.Append
           (Files.Paste.Resolved_Action'
              (Source_Path => To_Unbounded_String (Source),
               Dest_Path   => To_Unbounded_String (Dest),
               Skip        => False,
               Replaced    => True));

         Load := Files_Suite.Listings.Load_Directory (Dest_Dir, Settings);
         Files.Model.Initialize (Model, Dest_Dir, Load.Items, Root);
         Files.Model.Jobs.Set_Background_Transfers (Model, True);
         Files.Operations.Paste.Testing.Begin_Paste_Execution (Model, Actions, Files.File_System_Types.Drop_Move);
         Step := Files_Suite.Support.Models.Finish_Paste (Model, Settings);
         Files_Suite.Support.Assert_Equal
           (Step.Status, Files.Operation_Results.Operation_Success, "the move-replace paste succeeds");
         Assert (not Files.Model.Jobs.Foreground_Job_Is_Active (Model), "the move-replace paste finalizes");
         Assert
           (Head (Dest) = "new"
              and then not Ada.Directories.Exists (Source),
            "the move-replace overwrites the destination and consumes the source");

         Step := Complete_Operation
                       (Model, Settings, Operation_Commands.Undo_Last (Model, Settings));
         Files_Suite.Support.Assert_Equal
           (Step.Status, Files.Operation_Results.Operation_Success, "undo of a move-replace succeeds");
         Assert
           (Ada.Directories.Exists (Source)
              and then Head (Source) = "new",
            "undo of a move-replace returns the source to its origin");
         Assert
           (Ada.Directories.Exists (Dest)
              and then Head (Dest) = "old",
            "undo of a move-replace restores the overwritten original at the destination");
         Assert
           (not Files.Model.History.Redo_Available (Model),
            "a move paste that replaced an existing file is not redoable");
      end;

      Project_Tools.Files.Delete_Tree (Trash_Home);
   end Test_Undo_Paste_Replace;
