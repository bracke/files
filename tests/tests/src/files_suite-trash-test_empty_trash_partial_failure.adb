with Files.File_System.Trash.Testing;
with Files.Operations.Testing;
with Files.File_System.Permissions.Testing;
with Files_Suite.Listings;
with Files.Operation_Results;
with Files_Suite.Support.Guards;
with Files.Model.Jobs;
with Hostkit.Host;
with Hostkit.Metadata;
separate (Files_Suite.Trash)
   --  Emptying a trash one of whose entries cannot be removed says so: a
   --  partial empty when another entry went, a failed one when none did --
   --  in process and in a window (background transfers on, as the GUI always
   --  runs), where the emptying runs in a helper and the notice must survive
   --  the window's read of the trash view.
   procedure Test_Empty_Trash_Partial_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings     : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Trash_Home   : constant String := Root & "_empty_partial_xdg_data";
      Trash_File   : constant String := Join (Join (Trash_Home, "Trash"), "files");
      Trash_Info   : constant String := Join (Join (Trash_Home, "Trash"), "info");
      Keep_File    : constant String := Join (Root, "purge-me.txt");
      Locked_Dir   : constant String := Join (Root, "locked-dir");
      Locked_Child : constant String := Join (Locked_Dir, "inside.txt");
      Trashed_Lock : constant String := Join (Trash_File, "locked-dir");
      --  Restores what the test changes, on failure too.
      Environment  : Files_Suite.Support.Guards.Environment_Guard;
      Load         : Files.File_System.Directory_Load_Result;
      Model        : Files.Model.Window_Model;
      Result       : Files.Controller.Controller_Result;
      --  Where mode bits are native and the process is not elevated, mode 0
      --  on a folder stops its entries' removal: the lock must hold there,
      --  or the partial and failed reports below would go untested. Mode 0
      --  is no such lock elsewhere (an elevated POSIX process reads and
      --  removes past it; Windows mode bits are emulated), and the test
      --  says it skipped that half.
      Lock_Holds : constant Boolean := Hostkit.Metadata.Mode_Bits_Are_Native and then not Hostkit.Host.Is_Elevated;

      --  Re-open the locked payload so the fixture tree can be removed.
      procedure Unlock_Payload is
         Unlocked : constant Files.File_System.Mutation_Result :=
           Files.File_System.Permissions.Testing.Set_Permissions (Trashed_Lock, 8#755#);
         pragma Unreferenced (Unlocked);
      begin
         null;
      end Unlock_Payload;

      --  Empty a trash holding the locked folder and, With_Removable, a file
      --  that goes, with background transfers as Background says.
      procedure Run (Background, With_Removable : Boolean) is
         Leg  : constant String :=
           " (" & (if Background then "background" else "in process") & ", "
           & (if With_Removable then "partial" else "nothing removable") & ")";
         Step : Files.Operation_Results.Operation_Result;
      begin
         Reset_Root;
         Project_Tools.Files.Delete_Tree (Trash_Home);
         Ada.Environment_Variables.Clear ("FILES_TRASH_BACKEND");
         Ada.Environment_Variables.Set ("XDG_DATA_HOME", Trash_Home);
         Ada.Environment_Variables.Set ("FILES_TRASH_BACKEND", "xdg");

         --  One non-empty directory and, With_Removable, one ordinary file,
         --  all trashed.
         Ada.Directories.Create_Path (Locked_Dir);
         Write_File (Locked_Child, "child");
         if With_Removable then
            Write_File (Keep_File, "purge");
            Assert (Files.File_System.Trash.Testing.Move_To_Trash (Keep_File).Success,
                    "partial-empty setup trashes both entries: the file");
         end if;
         Assert (Files.File_System.Trash.Testing.Move_To_Trash (Locked_Dir).Success,
                 "partial-empty setup trashes the directory");

         --  Strip all permissions from the trashed directory so its child cannot be
         --  removed, forcing that one entry's purge to fail while the file succeeds.
         Assert
           (Files.File_System.Permissions.Testing.Set_Permissions (Trashed_Lock, 8#000#).Success,
            "partial-empty setup locks the trashed directory");

         Load := Files_Suite.Listings.Load_Directory (Files.File_System.Trash.Trash_Files_Directory, Settings);
         Assert (Load.Success, "partial-empty setup loads the trash view");
         Files.Model.Initialize (Model, To_String (Load.Path), Load.Items, Root);
         Files.Operations.Testing.Settle_Current_Is_Trash (Model);
         Files_Suite.Support.Assert_Equal
           (Files.Model.Item_Count (Model), (if With_Removable then 2 else 1),
            "the trash view lists the trashed entries" & Leg);
         Files.Model.Jobs.Set_Background_Transfers (Model, Background);

         --  Emptying must never crash; the ordinary file is always removed.
         Result := Files.Controller.Execute_Non_Settings_Command (Files.Commands.Empty_Trash_Command, Model, Settings);
         Step := Complete_Operation (Model, Settings, Result.Operation, Expect_Helper => Background);
         if Background then
            --  The emptied trash is read again in the window, and what is
            --  said below must outlast that read.
            Await_Scheduled_Read (Model, Settings, "emptying the trash" & Leg);
         else
            Await_View (Model, Settings);
         end if;
         Assert
           (Step.Status in Files.Operation_Results.Operation_Success | Files.Operation_Results.Operation_Failed,
            "empty trash returns a defined status without crashing" & Leg);
         Assert (not Ada.Directories.Exists (Join (Trash_File, "purge-me.txt")),
                 "the removable payload is purged" & Leg);
         Assert
           (not Ada.Directories.Exists (Join (Trash_Info, "purge-me.txt.trashinfo")),
            "the removable payload's sidecar is purged");

         --  Where the lock holds, the survivor is reported through the
         --  non-fatal partial diagnostic while the overall result stays
         --  success. The view is read again after the emptying -- in the
         --  background in a window -- and the notice is still said once it
         --  lands.
         if Lock_Holds then
            Assert (Ada.Directories.Exists (Trashed_Lock),
                    "the locked folder survives the emptying, as mode 0 stops its child's removal" & Leg);
            if With_Removable then
               Files_Suite.Support.Assert_Equal
                 (Step.Status,
                  Files.Operation_Results.Operation_Success,
                  "a partial empty still reports success" & Leg);
               Files_Suite.Support.Assert_Equal
                 (Files.Model.Last_Error_Key (Model),
                  "error.trash.empty_partial",
                  "a partial empty records the partial diagnostic" & Leg);
            else
               Assert (Files.Model.Last_Error_Key (Model) /= "",
                       "an empty that removed nothing says so" & Leg);
            end if;
            Files_Suite.Support.Assert_Equal
              (Files.Model.Item_Count (Model),
               1,
               "the un-removable entry remains in the reloaded trash view" & Leg);
         end if;

         --  Unlock and remove the fixture tree.
         Unlock_Payload;
         Project_Tools.Files.Delete_Tree (Trash_Home);
      end Run;
   begin
      Files_Suite.Support.Guards.Save (Environment, "XDG_DATA_HOME");
      Files_Suite.Support.Guards.Save (Environment, "HOME");
      Files_Suite.Support.Guards.Save (Environment, "FILES_TRASH_BACKEND");

      for Background in Boolean loop
         for With_Removable in Boolean loop
            Run (Background, With_Removable);
         end loop;
      end loop;
      if not Lock_Holds then
         Files_Suite.Support.Skip
           ("Test_Empty_Trash_Partial_Failure",
            "mode 0 stops no entry's removal here, so the partial and failed reports go untested");
      end if;
   exception
      when others =>
         Unlock_Payload;
         raise;
   end Test_Empty_Trash_Partial_Failure;
