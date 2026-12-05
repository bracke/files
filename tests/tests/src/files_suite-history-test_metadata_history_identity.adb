with Files.Operations.History.Testing;
with Files.File_System.Permissions.Testing;
with Files.Model.Jobs;
with Files.Operations.Metadata.Testing;
with Files.Operations.History;
with Files.Operations.Metadata;
with Files_Suite.Listings;
with Files.Operation_Results;
with Files.File_System.Permissions;
with Hostkit.Metadata;
with Files_Suite.Support.Guards;
with Files_Suite.Support.Disk;
separate (Files_Suite.History)
   procedure Test_Metadata_History_Identity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Source : constant String := Join (Root, "metadata-source");
      Held : constant String := Join (Root, "held-source");
      Model : aliased Files.Model.Window_Model;
      Paste : Files_Suite.Support.Guards.Paste_Guard (Model'Access);
      pragma Unreferenced (Paste);
      Load : Files.File_System.Directory_Load_Result;
      Step : Files.Operation_Results.Operation_Result;
      Mutation : Files.File_System.Mutation_Result;
      Uid, Gid : Files.Types.Account_Id;
      Available : Boolean;
      procedure Replace_And_Refuse (Forward : Boolean) is
         Retained : constant Boolean := Hostkit.Fs.Move_No_Replace (Source, Held);
      begin
         Assert
           (Retained,
            "retain the metadata history inode"
            & (if Retained then "" else Files_Suite.Support.Disk.Access_Report (Source)));
         Write_Binary_File (Source, "unrelated replacement");
         Mutation := Files.File_System.Permissions.Testing.Set_Permissions (Source, 8#640#);
         Assert (Mutation.Success, "give the replacement independent permissions");
         Step := Complete_Operation (Model, Settings,
           (if Forward then Operation_Commands.Redo_Last (Model, Settings)
            else Operation_Commands.Undo_Last (Model, Settings)),
              Expect_Helper => Files.Model.Jobs.Background_Transfers (Model));
         Await_View (Model, Settings);
         Files_Suite.Support.Assert_Equal
           (Step.Status,
            Files.Operation_Results.Operation_Failed,
            "metadata history refuses a replacement without changing its access bits: status");
         Files_Suite.Support.Assert_Equal
           (Mode_Of (Source, With_Special_Bits => True),
            8#640#,
            "metadata history refuses a replacement without changing its access bits: access bits");
         Assert (File_Is (Source, "unrelated replacement"),
                 "metadata history refuses a replacement without changing its access bits: content");
         Assert ((if Forward then Files.Model.History.Redo_Available (Model)
                  else Files.Model.History.Undo_Available (Model)),
                 "refused metadata history remains retryable");
         Mutation := Files.File_System.Delete_Permanently (Source);
         Assert (Mutation.Success and then Hostkit.Fs.Move_No_Replace (Held, Source),
                 "restore the owned metadata entry");
      end Replace_And_Refuse;
   begin
      if not Files.File_System.Permissions.Supports_Permissions then
         Files_Suite.Support.Skip ("Test_Metadata_History_Identity", "this host has no POSIX permissions to set");
         return;
      end if;
      for Background in Boolean loop
         for Kind in 1 .. 3 loop
            if Kind < 3 or else Files.File_System.Permissions.Supports_Ownership then
               Reset_Root;
               Write_Binary_File (Source, "owned bytes");
               Mutation := Files.File_System.Permissions.Testing.Set_Permissions (Source, 8#644#);
               Assert (Mutation.Success, "prepare metadata source");
               Load := Files_Suite.Listings.Load_Directory (Root, Settings);
               Files.Model.Initialize (Model, Root, Load.Items, Root);
               Files.Model.Jobs.Set_Background_Transfers (Model, True);
               Files.Operations.History.Testing.Clear_Undo (Model);
               Files.Model.Jobs.Set_Background_Transfers (Model, Background);
               Select_Name (Model, "metadata-source");
               if Kind < 3 then
                  Step :=
                    Files.Operations.Metadata.Testing.Set_Permissions_For
                      (Model, (if Kind = 1 then 0 else 8#600#), Settings);
               else
                  Hostkit.Metadata.File_Ownership (Source, Uid, Gid, Available);
                  Assert (Available, "read the current owner");
                  Step := Files.Operations.Metadata.Testing.Set_Ownership_For (Model, Uid, Gid, Settings);
               end if;
               Files_Suite.Support.Assert_Equal
                 (Step.Status,
                  Files.Operation_Results.Operation_Success,
                  "the live metadata change succeeds: " & To_String (Step.Error_Key));
               Replace_And_Refuse (False);
               Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings),
                 Expect_Helper => Files.Model.Jobs.Background_Transfers (Model));
               Await_View (Model, Settings);
               Assert (Step.Status = Files.Operation_Results.Operation_Success
                       and then Mode_Of (Source, With_Special_Bits => True) = 8#644#,
                       "metadata Undo can retry the restored inode, even from mode 000");
               Replace_And_Refuse (True);
               Step := Complete_Operation (Model, Settings, Operation_Commands.Redo_Last (Model, Settings),
                 Expect_Helper => Files.Model.Jobs.Background_Transfers (Model));
               Await_View (Model, Settings);
               Files_Suite.Support.Assert_Equal
                 (Step.Status,
                  Files.Operation_Results.Operation_Success,
                  "metadata Redo can retry the restored inode");
            end if;
         end loop;
      end loop;
   end Test_Metadata_History_Identity;
