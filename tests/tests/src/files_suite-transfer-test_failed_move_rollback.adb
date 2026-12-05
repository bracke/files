with Files.Operations.History.Testing;
with Files.File_System.Permissions.Testing;
with Files.Model.Jobs;
with Files.Operations.History;
with Files.Operations.Paste;
with Files.File_System_Types;
with Files_Suite.Listings;
with Files.Operation_Results;
with Files_Suite.Support.Guards;
with Files_Suite.Support.Disk;
separate (Files_Suite.Transfer)
   procedure Test_Failed_Move_Rollback (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model : aliased Files.Model.Window_Model;
      Paste : Files_Suite.Support.Guards.Paste_Guard (Model'Access);
      pragma Unreferenced (Paste);
      Load : Files.File_System.Directory_Load_Result;
      Step : Files.Operation_Results.Operation_Result;
      Mutation : Files.File_System.Mutation_Result;
      Sources : Files.Types.String_Vectors.Vector;
      Source_Parent : constant String := Join (Root, "source");
      Destination : constant String := Join (Root, "destination");
      --  Restores what the test changes, on failure too.
      Environment : Files_Suite.Support.Guards.Environment_Guard;
      procedure Restore is
      begin
         Files_Suite.Support.Disk.Allow_Deletion (Join (Source_Parent, "item.txt"));
         if Ada.Directories.Exists (Source_Parent) then
            Mutation := Files.File_System.Permissions.Testing.Set_Permissions (Source_Parent, 8#755#);
         end if;
      end Restore;
   begin
      Files_Suite.Support.Guards.Save (Environment, "XDG_DATA_HOME");
      for Background in Boolean loop
         for Replace in Boolean loop
            Reset_Root;
            Ada.Directories.Create_Directory (Source_Parent);
            Ada.Directories.Create_Directory (Destination);
            Ada.Environment_Variables.Set ("XDG_DATA_HOME", Join (Root, "xdg"));
            Write_Binary_File (Join (Source_Parent, "item.txt"), "source bytes");
            if Replace then
               Write_Binary_File (Join (Destination, "item.txt"), "original bytes");
            end if;
            Load := Files_Suite.Listings.Load_Directory (Destination, Settings);
            Files.Model.Initialize (Model, Destination, Load.Items, Root);
            Files.Operations.History.Testing.Clear_Undo (Model);
            Files.Model.Jobs.Set_Background_Transfers (Model, Background);
            Sources.Clear;
            Sources.Append (To_Unbounded_String (Join (Source_Parent, "item.txt")));
            Mutation := Files.File_System.Permissions.Testing.Set_Permissions (Source_Parent, 8#555#);
            Assert (Mutation.Success, "deny source unlink and rename");
            --  A locked folder does not stop its item going on Windows, where
            --  the item keeps DELETE through the ACE it inherited.
            Files_Suite.Support.Disk.Forbid_Deletion (Join (Source_Parent, "item.txt"));
            Step := Files.Operations.Paste.Begin_Paste
              (Model, Settings, Sources, Files.File_System_Types.Drop_Move, False);
            if Replace then
               Step := Files.Operations.Paste.Resolve_Paste_Conflict
                 (Model, Settings, Files.Operations.Paste.Choice_Replace, True);
            end if;
            Step := Complete_Operation (Model, Settings, Step, Expect_Helper => Background);
            Await_View (Model, Settings);
            Files_Suite.Support.Disk.Allow_Deletion (Join (Source_Parent, "item.txt"));
            Mutation := Files.File_System.Permissions.Testing.Set_Permissions (Source_Parent, 8#755#);
            Files_Suite.Support.Assert_Equal
              (Step.Status,
               Files.Operation_Results.Operation_Failed,
               "a refused move leaves its source intact and no unusable Undo entry: the move fails");
            Assert (File_Has_Bytes (Join (Source_Parent, "item.txt"), "source bytes"),
                    "a refused move leaves its source intact and no unusable Undo entry: source intact");
            Assert (not Files.Model.History.Undo_Available (Model),
                    "a refused move leaves its source intact and no unusable Undo entry: no Undo entry");
            Assert ((if Replace then File_Has_Bytes (Join (Destination, "item.txt"), "original bytes")
                     else not Ada.Directories.Exists (Join (Destination, "item.txt"))),
                    "the published copy is removed and a replaced destination is restored");
         end loop;
      end loop;
      Restore;
   exception
      when others =>
         Restore;
         raise;
   end Test_Failed_Move_Rollback;
