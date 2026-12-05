with Files.Operations.Undo_Recording.Testing;
with Files.Model.Jobs;
with Files.Operations.Paste.Testing;
with Files.Operations.Paste;
with Files.File_System_Types;
with Files.File_System.Recovery_Registry;
with Files.Operation_Results;
with Files_Suite.Support.Guards;
with Files_Suite.Support.Disk;
with Files_Suite.Support.Models;
separate (Files_Suite.Transfer)
   procedure Test_Native_Replace_Recovery (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Source   : constant String := Join (Root, "native-source");
      Dest     : constant String := Join (Root, "native-dest");
      Model    : aliased Files.Model.Window_Model;
      Paste : Files_Suite.Support.Guards.Paste_Guard (Model'Access);
      pragma Unreferenced (Paste);
      Actions  : Files.Paste.Resolved_Action_Vectors.Vector;
      Step     : Files.Operation_Results.Operation_Result;
      Backup   : Files.Types.UString;
      Result   : Files.File_System.Mutation_Result;
      Paths    : Files.Types.String_Vectors.Vector;
      Relative_Target : constant String := "files-recovery-relative-target.txt";
      Relative_Registry : constant String :=
        "files-relative-recovery-" & Ada.Directories.Simple_Name (Root);
      Registry_Source : constant String := Join (Root, "registry-source");

      --  Restores what the test changes, on failure too.
      Environment : Files_Suite.Support.Guards.Environment_Guard;
   begin
      Files_Suite.Support.Guards.Save (Environment, "FILES_TRASH_BACKEND");
      Reset_Root;
      declare
         Fake_Stage : constant String := Join (Root, ".files-recovery-900");
         Fake_Payload : constant String := Join (Fake_Stage, "payload");
      begin
         Ada.Directories.Create_Directory (Fake_Stage);
         Write_Binary_File (Fake_Payload, "unowned");
         Write_Binary_File (Join (Fake_Stage, "original"), Dest);
         Assert
           (not Files.File_System.Recovery_Registry.Is_Recovery_Payload (Fake_Payload),
            "a matching filename without an ownership record is not recovery data");
         Assert
           (Ada.Directories.Exists (Fake_Payload),
            "the recovery gate leaves recovery-shaped user data alone");
         Project_Tools.Files.Delete_Tree (Fake_Stage);
      end;
      Write_Binary_File (Registry_Source, "registry payload");
      declare
         --  FILES_TEST_TEMP comes back as soon as this preserve is done.
         Test_Temp : Files_Suite.Support.Guards.Environment_Guard;
      begin
         Files_Suite.Support.Guards.Save (Test_Temp, "FILES_TEST_TEMP");
         Ada.Environment_Variables.Set ("FILES_TRASH_BACKEND", "windows");
         Ada.Environment_Variables.Set ("FILES_TEST_TEMP", Relative_Registry);
         Result := Files.File_System.Recovery_Registry.Preserve_For_Replace (Registry_Source, Backup);
      end;
      Assert
        (not Result.Success,
         "a relative recovery registry root cannot redirect private records into the process directory: refused");
      Files_Suite.Support.Assert_Equal
        (Length (Backup),
         0,
         "a relative recovery registry root cannot redirect private records into the process directory: no backup");
      Assert
        (Project_Tools.Files.File_Contains (Registry_Source, "registry payload"),
         "a relative recovery registry root cannot redirect private records into the process directory: source kept");
      Assert
        (not Ada.Directories.Exists (Relative_Registry),
         "a relative recovery registry root cannot redirect private records into the process directory"
         & ": nothing written to the process directory");
      Ada.Directories.Delete_File (Registry_Source);
      Write_Binary_File (Source, "new");
      Write_Binary_File (Dest, "original");
      Actions.Append (Files.Paste.Resolved_Action'
                        (To_Unbounded_String (Source), To_Unbounded_String (Dest), False, True));
      for Backend of Files.Types.String_Vectors.Vector'([To_Unbounded_String ("windows"),
                                                       To_Unbounded_String ("macos")]) loop
         Ada.Environment_Variables.Set ("FILES_TRASH_BACKEND", To_String (Backend));
         for Background in Boolean loop
            Files.Model.Initialize (Model, Root, Files.Items.Item_Vectors.Empty_Vector, Root);
            Files.Model.Jobs.Set_Background_Transfers (Model, True);
            Files.Model.Jobs.Set_Background_Transfers (Model, Background);
            Files.Operations.Paste.Testing.Begin_Paste_Execution (Model, Actions, Files.File_System_Types.Drop_Copy);
            Step := Files_Suite.Support.Models.Finish_Paste (Model, Settings);
            Files_Suite.Support.Assert_Equal
              (Step.Status,
               Files.Operation_Results.Operation_Success,
               "Replace succeeds with a restorable native-backend backup");
            Files_Suite.Support.Assert_Equal
              (Project_Tools.Files.Read_Raw_File (Dest),
               "new",
               "Replace publishes the new copy");
            Step := Complete_Operation
                       (Model, Settings, Operation_Commands.Undo_Last (Model, Settings),
                         Expect_Helper => Files.Model.Jobs.Background_Transfers (Model));
            --  Failed once on CI (2026-10-22) with no publish error beside it:
            --  name the status and key, so the next failure says which.
            Files_Suite.Support.Assert_Equal
              (Step.Status,
               Files.Operation_Results.Operation_Success,
               "native-backend Replace is undoable (" & To_String (Backend)
               & (if Background then ", background" else ", foreground") & "): "
               & Files.Operation_Results.Operation_Status'Image (Step.Status) & " " & To_String (Step.Error_Key));
            Files_Suite.Support.Assert_Equal
              (Project_Tools.Files.Read_Raw_File (Dest),
               "original",
               "Undo restores the overwritten original");
            Assert (not Files.Model.History.Redo_Available (Model), "Replace with a backup remains undo-only");
         end loop;
      end loop;
      Result := Files.File_System.Recovery_Registry.Preserve_For_Replace (Dest, Backup);
      Assert (Result.Success, "the rollback failure fixture preserves the original");
      declare
         Owner_Path : constant String :=
           Join
             (Ada.Directories.Containing_Directory (To_String (Backup)),
              ".files-recovery-owner");
         Owner_Alias : constant String := Join (Root, "recovery-owner-hardlink");
         Owner_Data : constant String :=
           Project_Tools.Files.Read_Raw_File (Owner_Path);
      begin
         if Hostkit.Fs.Create_Hard_Link (Owner_Path, Owner_Alias) then
            Assert
              (not Files.File_System.Recovery_Registry.Is_Recovery_Payload (To_String (Backup)),
               "recovery rejects a multiply-linked ownership record");
            Ada.Directories.Delete_File (Owner_Alias);
         else
            Files_Suite.Support.Disk.Link_Not_Made ("Test_Native_Replace_Recovery", Files_Suite.Support.Disk.Hard_Link);
         end if;
         Write_Binary_File (Owner_Path, Owner_Data & "trailing");
         Assert
           (not Files.File_System.Recovery_Registry.Is_Recovery_Payload (To_String (Backup)),
            "recovery ownership records reject trailing data");
         Write_Binary_File (Owner_Path, Owner_Data);
         Assert
           (Files.File_System.Recovery_Registry.Is_Recovery_Payload (To_String (Backup)),
            "restoring the exact ownership record restores recognition");
      end;
      declare
         Registered : constant Files.Types.String_Vectors.Vector :=
           Files.File_System.Recovery_Registry.Registered_Recovery_Payloads;
         Found : Boolean := False;
         Intruder : constant String := Join
           (Ada.Directories.Containing_Directory (To_String (Backup)), "unrelated");
      begin
         for Payload of Registered loop
            Found := Found or else Payload = Backup;
         end loop;
         Assert (Found, "native recovery is discoverable without knowing its parent directory");
         Ada.Directories.Delete_File
           (Join (Ada.Directories.Containing_Directory (To_String (Backup)), "original"));
         Files_Suite.Support.Assert_Equal
           (Files.File_System.Trash.Trash_Original_Path (To_String (Backup)),
            Dest,
            "the ownership record retains the original path when the legacy sidecar is lost");
         Write_Binary_File (Intruder, "must survive");
         Result := Files.File_System.Trash.Delete_Trashed_Item (To_String (Backup));
         Assert
           (not Result.Success and then Ada.Directories.Exists (Intruder),
            "discard refuses a recovery directory containing unknown data");
         Ada.Directories.Delete_File (Intruder);
      end;
      Result := Files.File_System.Trash.Restore_From_Trash
        (To_String (Backup), Expected_Original => Relative_Target);
      Assert (not Result.Success, "recovery refuses a relative caller-supplied restore path: refused");
      Assert
        (Ada.Directories.Exists (To_String (Backup)),
         "recovery refuses a relative caller-supplied restore path: backup kept");
      Assert
        (not Ada.Directories.Exists (Relative_Target),
         "recovery refuses a relative caller-supplied restore path: relative target not created");
      Result := Files.File_System.Trash.Restore_From_Trash
        (To_String (Backup),
         Expected_Original => Dest & Character'Val (0) & "suffix");
      Assert
        (not Result.Success and then Ada.Directories.Exists (To_String (Backup)),
         "recovery refuses a caller-supplied restore path containing NUL");
      Write_Binary_File (Dest, "unrelated");
      Result := Files.File_System.Trash.Restore_From_Trash (To_String (Backup));
      Assert (not Result.Success and then Ada.Directories.Exists (To_String (Backup)),
              "a failed rollback preserves its backup for retry");
      Files_Suite.Support.Assert_Equal
        (Project_Tools.Files.Read_Raw_File (Dest),
         "unrelated",
         "rollback never overwrites a collision");
      Paths.Append (Backup);
      Files.Operations.Undo_Recording.Testing.Record_Undo
        (Model, Files.Undo.History.Undo_Restore_Trash,
         Files_Suite.Support.Models.Undo_Items (Paths), Redoable => False);
      Ada.Directories.Delete_File (Dest);
      Step := Complete_Operation
                       (Model, Settings, Operation_Commands.Undo_Last (Model, Settings),
                         Expect_Helper => Files.Model.Jobs.Background_Transfers (Model));
      Files_Suite.Support.Assert_Equal
        (Step.Status,
         Files.Operation_Results.Operation_Success,
         "recovery Undo can retry after a rollback collision");
      Files_Suite.Support.Assert_Equal
        (Project_Tools.Files.Read_Raw_File (Dest),
         "original",
         "recovery retry restores the original bytes");
   end Test_Native_Replace_Recovery;
