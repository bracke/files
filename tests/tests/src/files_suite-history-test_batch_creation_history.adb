with Files.Operations.Undo_Recording.Testing;
with Files.Operations.History.Testing;
with Files.Model.Jobs;
with Files.Operations.History;
with Files.Model.Filtering;
with Files_Suite.Listings;
with Files.Operation_Results;
with Files_Suite.Support.Guards;
with Files_Suite.Support.Models;
separate (Files_Suite.History)
   procedure Test_Batch_Creation_History (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Zlib.Status_Code;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model : aliased Files.Model.Window_Model;
      Paste : Files_Suite.Support.Guards.Paste_Guard (Model'Access);
      pragma Unreferenced (Paste);
      Load : Files.File_System.Directory_Load_Result;
      Step : Files.Operation_Results.Operation_Result;
      Status : Zlib.Status_Code;
      Prior : Files.Types.String_Vectors.Vector;
      Created : Files.Types.String_Vectors.Vector;
   begin
      for Background in Boolean loop
         for Extracting in Boolean loop
            for Partial in Boolean loop
               Reset_Root;
               Write_Binary_File (Join (Root, "a.txt"), "a bytes");
               Write_Binary_File (Join (Root, "b.txt"), "b bytes");
               Write_Binary_File (Join (Root, "prior"), "prior action");
               if Extracting then
                  Zlib.ZIP_File (Join (Root, "a.txt"), Join (Root, "a.zip"), "a.txt", Status => Status);
                  Assert (Status = Zlib.Ok, "prepare first archive");
                  Zlib.ZIP_File (Join (Root, "b.txt"), Join (Root, "b.zip"), "b.txt", Status => Status);
                  Assert (Status = Zlib.Ok, "prepare second archive");
               end if;
               Load := Files_Suite.Listings.Load_Directory (Root, Settings);
               Files.Model.Initialize (Model, Root, Load.Items, Root);
               Files.Model.Jobs.Set_Background_Transfers (Model, True);
               Files.Operations.History.Testing.Clear_Undo (Model);
               Prior.Clear;
               Prior.Append (To_Unbounded_String (Join (Root, "prior")));
               Files.Operations.Undo_Recording.Testing.Record_Undo
                 (Model, Files.Undo.History.Undo_Delete_Created, Files_Suite.Support.Models.Undo_Items (Prior),
                  Redoable => False);
               Files.Model.Filtering.Set_Filter (Model, (if Extracting then ".zip" else ".txt"));
               Files.Model.Selection.Select_All_Visible (Model);
               Files.Model.Jobs.Set_Background_Transfers (Model, Background);
               if Partial then
                  if Extracting then
                     Write_Binary_File (Join (Root, "b.zip"), "invalid archive");
                  else
                     Ada.Directories.Delete_File (Join (Root, "b.txt"));
                  end if;
               end if;
               Step := Complete_Operation
                 (Model, Settings, (if Extracting then Operation_Commands.Extract_Selected (Model, Settings)
                                    else Operation_Commands.Duplicate_Selected (Model, Settings)),
                                      Expect_Helper => Background);
               Await_View (Model, Settings);
               Created := Files.Model.History.Undo_From_Paths (Model);
               Files_Suite.Support.Assert_Equal
                 (Step.Status,
                  (if Partial then Files.Operation_Results.Operation_Failed
                   else Files.Operation_Results.Operation_Success),
                  "successful and partial batches add one action without replacing prior history: status");
               Files_Suite.Support.Assert_Equal
                 (Natural (Files.Model.History.Undo_Entries (Model).Length),
                  2,
                  "successful and partial batches add one action without replacing prior history: history length");
               Files_Suite.Support.Assert_Equal
                 (Natural (Created.Length),
                  (if Partial then 1 else 2),
                  "successful and partial batches add one action without replacing prior history: created paths");
               if Partial then
                  declare
                     Expected_Name : constant String :=
                       (if Extracting then "a" else "a (copy).txt");
                  begin
                     --  The first item committed before the second failed. It
                     --  must be present in the refreshed model, not merely on
                     --  disk and in the Undo entry.
                     Files.Model.Filtering.Set_Filter (Model, "");
                     Assert
                       (Files_Suite.Support.Models.Visible_Index_Of (Model, Expected_Name) /= 0
                        and then Files.Model.Last_Error_Key (Model) =
                          (if Extracting then "error.extract.damaged" else "error.duplicate.failed"),
                        "partial batches refresh committed outputs and retain their diagnostic");
                  end;
               end if;
               Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings),
                 Expect_Helper => Background);
               Await_View (Model, Settings);
               for Path of Created loop
                  Assert (not Ada.Directories.Exists (To_String (Path)),
                          "one Undo removes every committed batch member");
               end loop;
               declare
                  Replacement : constant String := To_String (Created.First_Element);
                  Keep : constant String := (if Extracting then Join (Replacement, "keep.txt") else Replacement);
               begin
                  if Extracting then
                     Ada.Directories.Create_Directory (Replacement);
                  end if;
                  Write_Binary_File (Keep, "unrelated replacement");
                  Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings),
                    Expect_Helper => Background);
                  Await_View (Model, Settings);
                  Files_Suite.Support.Assert_Equal
                    (Step.Status,
                     Files.Operation_Results.Operation_Success,
                     "the next Undo reaches the prior action and never touches a recreated batch path: status");
                  Assert (not Files.Model.History.Undo_Available (Model),
                          "the next Undo reaches the prior action and never touches a recreated batch path: "
                          & "history empty");
                  Assert (not Ada.Directories.Exists (Join (Root, "prior")),
                          "the next Undo reaches the prior action and never touches a recreated batch path: "
                          & "prior action undone");
                  Assert (File_Is (Keep, "unrelated replacement"),
                          "the next Undo reaches the prior action and never touches a recreated batch path: "
                          & "replacement kept");
               end;
            end loop;
         end loop;
      end loop;
   end Test_Batch_Creation_History;
