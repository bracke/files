with Ada.Environment_Variables;
with Files.File_System.Testing;
with Files.File_System.Transfer;
with Files.File_System_Types;
with Files.Jobs.Copy_Context;
with Files.Model.Jobs;
with Files.Operation_Results;
with Files.Operations.Paste;
with Files_Suite.Support.Guards;
with Files_Suite.Support.Models;
with Files_Suite.Support.Timing;
separate (Files_Suite.Transfer)
   --  With Check copies on, a copy is read back and compared: a good one is
   --  kept, one the disk changed is not, and says so; without it nothing is
   --  read back.
   procedure Test_Checked_Copies (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Source   : constant String := Join (Root, "checked-source");
      Dest_Dir : constant String := Join (Root, "checked-dest");
      Dest     : constant String := Join (Dest_Dir, "checked-source");
      Batch    : Files.Jobs.Copy_Context.Session := Files.Jobs.Copy_Context.Create;

      function Copy (Replace : Boolean := False) return Files.File_System.Mutation_Result is
         Replaced, Replaced_Identity, Identity, Revision : Files.Types.UString;
      begin
         return Files.File_System.Transfer.Import_Replacing
           (Source, Dest, Files.File_System_Types.Drop_Copy, Replace => Replace,
            Replaced => Replaced, Replaced_Identity => Replaced_Identity,
            Created_Identity => Identity, Created_Tree_Revision => Revision, Batch => Batch);
      end Copy;

      --  Paste the source as a window does, its helper spoiling what it
      --  writes; the message shown at the end.
      function Pasted (Check : Boolean) return String is
         Model       : aliased Files.Model.Window_Model;
         Paste       : Files_Suite.Support.Guards.Paste_Guard (Model'Access);
         pragma Unreferenced (Paste);
         Environment : Files_Suite.Support.Guards.Environment_Guard;
         Settings    : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
         Step        : Files.Operation_Results.Operation_Result;
      begin
         Settings.Check_Copies := Check;
         Files_Suite.Support.Models.Open_Folder (Model, Dest_Dir, Settings);
         Files_Suite.Support.Guards.Save (Environment, "FILES_TEST_COPY_SPOIL");
         Ada.Environment_Variables.Set ("FILES_TEST_COPY_SPOIL", "1");
         Step := Files.Operations.Paste.Begin_Paste_To
           (Model, Settings, Files.Types.String_Vectors.Vector'[To_Unbounded_String (Source)], Dest_Dir);
         Assert
           (Files.Operation_Results."=" (Step.Status, Files.Operation_Results.Operation_Success), "the paste begins");
         for Attempt in Files_Suite.Support.Timing.Polling loop
            exit when not Files.Model.Jobs.Foreground_Job_Is_Active (Model);
            Step := Files.Job_Drivers.Foreground.Advance (Model, Settings, 1);
         end loop;
         Assert (not Files.Model.Jobs.Foreground_Job_Is_Active (Model), "the paste ends");
         return To_String (Step.Error_Key);
      end Pasted;

      Result : Files.File_System.Mutation_Result;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Dest_Dir);
      Write_Filler_File (Source, 'w', 300_000);
      Files.Jobs.Copy_Context.Set_Checked (Batch, True);

      Result := Copy;
      Assert (Result.Success, "a good copy passes: " & To_String (Result.Error_Key));
      Assert (Project_Tools.Files.Read_Raw_File (Dest) = Project_Tools.Files.Read_Raw_File (Source), "and is kept");

      --  A spoilt one put over it: the one that was there stays.
      Files.File_System.Testing.Spoil_Copies;
      Result := Copy (Replace => True);
      Files_Suite.Support.Assert_Equal
        (To_String (Result.Error_Key), "error.io.copy_differs", "a copy that differs says so");
      Assert (not Result.Success, "and fails");
      Assert (Project_Tools.Files.Read_Raw_File (Dest) = Project_Tools.Files.Read_Raw_File (Source),
              "what it was to replace is back");

      --  Nobody looks where it is not asked for.
      Ada.Directories.Delete_File (Dest);
      Files.Jobs.Copy_Context.Set_Checked (Batch, False);
      Result := Copy;
      Files.File_System.Testing.Stop_Spoiling_Copies;
      Assert (Result.Success and then Project_Tools.Files.Read_Raw_File (Dest) (1) = '#',
              "unchecked, the same copy passes");
      Ada.Directories.Delete_File (Dest);

      --  The setting reaches the helper that copies.
      Files_Suite.Support.Assert_Equal
        (Pasted (Check => True), "error.io.copy_differs", "a paste says what became of it");
      Assert (not Ada.Directories.Exists (Dest), "and leaves no spoilt copy");
      Files_Suite.Support.Assert_Equal (Pasted (Check => False), "", "unchecked, it goes through");
      Assert (Ada.Directories.Exists (Dest), "and the copy is there");
   exception
      when others =>
         Files.File_System.Testing.Stop_Spoiling_Copies;
         raise;
   end Test_Checked_Copies;
