with Files_Suite.Support.Disk;
with Files.Operations.History.Testing;
with Files.Model.Jobs;
with Files.File_System.Transfer.Testing;
with Files.Operations.History;
with Files.Operations.Paste;
with Files.File_System_Types;
with Files.File_System.Transfer;
with Files_Suite.Listings;
with Files.Operation_Results;
with Files.File_System.Testing;
with Files_Suite.Support.Guards;
separate (Files_Suite.Transfer)
   procedure Test_Copy_Destination_Revalidation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Source : constant String := Join (Root, "source");
      Child : constant String := Join (Source, "child");
      Parent : constant String := Join (Root, "destination");
      Dest : constant String := Join (Parent, "source");
      Model : aliased Files.Model.Window_Model;
      Paste : Files_Suite.Support.Guards.Paste_Guard (Model'Access);
      pragma Unreferenced (Paste);
      Load : Files.File_System.Directory_Load_Result;
      Step : Files.Operation_Results.Operation_Result;
      Mutation : Files.File_System.Mutation_Result;
      Paths : Files.Types.String_Vectors.Vector;
      Plans : Files.File_System.Transfer.Drop_Import_Result;
      procedure Check_Source is
      begin
         Load := Files_Suite.Listings.Load_Directory (Child, Settings);
         Assert (Load.Success and then Load.Items.Is_Empty,
                 "refusing a descendant copy leaves no staging or recursive copies");
         Assert (File_Has_Bytes (Join (Source, "original"), "original bytes"), "the source is unchanged");
      end Check_Source;
   begin
      --  On Windows too: the destination's links and junctions are resolved
      --  (Files.IO.Fs_Primitives.Real_Name) though its Full_Name reads text.
      Settings.Show_Hidden_Files := True;
      for Background in Boolean loop
         Reset_Root;
         Ada.Directories.Create_Path (Child);
         Ada.Directories.Create_Directory (Parent);
         Write_Binary_File (Join (Source, "original"), "original bytes");
         Mutation := Files.File_System.Transfer.Testing.Copy_Tree (Source, Join (Child, "copy"));
         Assert (not Mutation.Success, "the copy operation itself refuses its own descendants");
         Check_Source;
         Load := Files_Suite.Listings.Load_Directory (Root, Settings);
         Files.Model.Initialize (Model, Root, Load.Items, Root);
         Files.Model.Jobs.Set_Background_Transfers (Model, True);
         Files.Operations.History.Testing.Clear_Undo (Model);
         Files.Model.Jobs.Set_Background_Transfers (Model, Background);
         Paths.Clear;
         Paths.Append (To_Unbounded_String (Source));
         Step := Complete_Operation
           (Model, Settings, Files.Operations.Paste.Begin_Paste_To (Model, Settings, Paths, Parent),
             Expect_Helper => Background);
         Await_View (Model, Settings);
         Files_Suite.Support.Assert_Equal (Step.Status, Files.Operation_Results.Operation_Success,
                                           "make the original copy");
         Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings),
           Expect_Helper => Background);
         Await_View (Model, Settings);
         Files_Suite.Support.Assert_Equal (Step.Status, Files.Operation_Results.Operation_Success, "Undo the copy");
         Ada.Directories.Delete_Directory (Parent);
         if not Hostkit.Fs.Create_Link (Child, Parent) then
            --  The rest redirects the destination through this link.
            Files_Suite.Support.Disk.Link_Not_Made ("Test_Copy_Destination_Revalidation");
            return;
         end if;
         Paths.Clear;
         Paths.Append (To_Unbounded_String (Source));
         Plans := Files.File_System.Transfer.Plan_Drop_Import
           (Paths, Parent, Files.File_System_Types.Drop_Copy);
         Assert
           (not Plans.Success
            and then To_String (Plans.Error_Key) = "error.drop.into_self",
            "planning resolves a destination alias into the source tree");

         declare
            Stay : constant String := Join (Child, "stay.txt");
         begin
            Write_Binary_File (Stay, "stay");
            Paths.Clear;
            Paths.Append (To_Unbounded_String (Stay));
            Plans := Files.File_System.Transfer.Plan_Drop_Import
              (Paths, Parent, Files.File_System_Types.Drop_Move);
            Assert
              (Plans.Success, "a move through an alias to the same directory is planned as a no-op: planned");
            Files_Suite.Support.Assert_Equal
              (Natural (Plans.Plans.Length),
               1,
               "a move through an alias to the same directory is planned as a no-op: plan count");
            Files_Suite.Support.Assert_Equal
              (To_String (Plans.Plans.First_Element.Destination_Path),
               Stay,
               "a move through an alias to the same directory is planned as a no-op: destination");
            Mutation := Files.File_System.Transfer.Testing.Execute_Drop_Import (Plans.Plans);
            Assert
              (Mutation.Success, "the aliased same-directory move keeps the original name and bytes: succeeds");
            Assert
              (File_Is (Stay, "stay"),
               "the aliased same-directory move keeps the original name and bytes: bytes");
            Assert
              (not Ada.Directories.Exists (Join (Child, "stay 2.txt")),
               "the aliased same-directory move keeps the original name and bytes: no renamed copy");
            Ada.Directories.Delete_File (Stay);
         end;
         Mutation := Files.File_System.Transfer.Testing.Copy_Tree (Source, Dest);
         Assert (not Mutation.Success, "direct copies resolve destination-parent aliases");
         Step := Complete_Operation (Model, Settings, Operation_Commands.Redo_Last (Model, Settings),
           Expect_Helper => Background);
         Await_View (Model, Settings);
         Assert (Step.Status = Files.Operation_Results.Operation_Failed
                 and then Files.Model.History.Redo_Available (Model),
                 "Redo refuses a newly redirected descendant and retains retryable history");
         Check_Source;
         Assert (Hostkit.Fs.Delete_Link (Parent), "remove the destination alias");
         Ada.Directories.Create_Directory (Parent);
         Step := Complete_Operation (Model, Settings, Operation_Commands.Redo_Last (Model, Settings),
           Expect_Helper => Background);
         Await_View (Model, Settings);
         Assert (Step.Status = Files.Operation_Results.Operation_Success
                 and then File_Has_Bytes (Join (Dest, "original"), "original bytes"),
                 "Redo can be retried after repairing the destination");
      end loop;
   end Test_Copy_Destination_Revalidation;
