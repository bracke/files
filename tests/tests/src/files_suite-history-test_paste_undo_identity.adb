with Files.Operations.History.Testing;
with Files.Model.Jobs;
with Files.Operations.Paste.Testing;
with Files.Operations.History;
with Files.Operations.Paste;
with Files.File_System_Types;
with Files_Suite.Listings;
with Files.Model.Testing;
with Files.Operation_Results;
with Files_Suite.Support.Guards;
with Files_Suite.Support.Timing;
separate (Files_Suite.History)
   procedure Test_Paste_Undo_Identity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model : aliased Files.Model.Window_Model;
      Paste : Files_Suite.Support.Guards.Paste_Guard (Model'Access);
      pragma Unreferenced (Paste);
      Load : Files.File_System.Directory_Load_Result;
      Step : Files.Operation_Results.Operation_Result;
      Mutation : Files.File_System.Mutation_Result;
   begin
      for Mode in Files.File_System_Types.Drop_Import_Mode loop
         for Background in Boolean loop
            Reset_Root;
            Ada.Directories.Create_Directory (Join (Root, "inbox"));
            Write_Binary_File (Join (Join (Root, "inbox"), "a.txt"), "a bytes");
            Write_Binary_File (Join (Join (Root, "inbox"), "b.txt"), "b bytes");
            Load := Files_Suite.Listings.Load_Directory (Root, Settings);
            Files.Model.Initialize (Model, Root, Load.Items, Root);
            Files.Model.Jobs.Set_Background_Transfers (Model, True);
            Files.Operations.History.Testing.Clear_Undo (Model);
            Files.Model.Jobs.Set_Background_Transfers (Model, Background);
            declare
               Actions : Files.Paste.Resolved_Action_Vectors.Vector;
               A : constant String := Join (Root, "a.txt");
               B : constant String := Join (Root, "b.txt");
               Saved_A : constant String := Join (Root, "saved-a.txt");
            begin
               Actions.Append (Files.Paste.Resolved_Action'
                 (To_Unbounded_String (Join (Join (Root, "inbox"), "a.txt")), To_Unbounded_String (A), False, False));
               Actions.Append (Files.Paste.Resolved_Action'
                 (To_Unbounded_String (Join (Join (Root, "inbox"), "b.txt")), To_Unbounded_String (B), False, False));
               Files.Operations.Paste.Testing.Begin_Paste_Execution (Model, Actions, Mode, False);
               for Attempt in Files_Suite.Support.Timing.Polling loop
                  Step := Files.Job_Drivers.Foreground.Advance (Model, Settings, 1);
                  exit when Files.Model.Testing.Paste_Execution_Done (Model) = 1;
               end loop;
               Files_Suite.Support.Assert_Equal
                 (Files.Model.Testing.Paste_Execution_Done (Model),
                  1,
                  "the first paste member commits");
               Assert (Hostkit.Fs.Move_No_Replace (A, Saved_A), "retain the first owned entry between batches");
               Write_Binary_File (A, "unrelated a");
               Files_Suite.Support.Discard (Complete_Operation (Model, Settings, Step, Expect_Helper => Background));
               Await_View (Model, Settings);
               Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings),
                 Expect_Helper => Background);
               Await_View (Model, Settings);
               Files_Suite.Support.Assert_Equal
                 (Step.Status,
                  Files.Operation_Results.Operation_Failed,
                  "later paste steps cannot recapture a replacement as an owned entry: status");
               Assert
                 (File_Is (A, "unrelated a"),
                  "later paste steps cannot recapture a replacement as an owned entry: A replacement kept");
               Assert
                 (not Ada.Directories.Exists (B),
                  "later paste steps cannot recapture a replacement as an owned entry: B not created");
               Mutation := Files.File_System.Delete_Permanently (A);
               Assert (Mutation.Success and then Hostkit.Fs.Move_No_Replace (Saved_A, A),
                       "restore the owned first entry");
               Write_Binary_File (B, "unrelated b");
               Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings),
                 Expect_Helper => Background);
               Await_View (Model, Settings);
               Files_Suite.Support.Assert_Equal
                 (Step.Status,
                  Files.Operation_Results.Operation_Success,
                  "partial Undo retries preserve unrelated entries at already reversed paths: status");
               Assert
                 (not Ada.Directories.Exists (A),
                  "partial Undo retries preserve unrelated entries at already reversed paths: A removed");
               Assert
                 (File_Is (B, "unrelated b"),
                  "partial Undo retries preserve unrelated entries at already reversed paths: B replacement kept");
            end;
         end loop;
      end loop;
   end Test_Paste_Undo_Identity;
