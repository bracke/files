with Files.Operations.History.Testing;
with Files.Model.Jobs;
with Files.Operations.History;
with Files.Model.Filtering;
with Files_Suite.Listings;
with Files.Operation_Results;
with Files_Suite.Support.Guards;
separate (Files_Suite.History)
   procedure Test_Batch_Undo_Covers_Every_Item (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Zlib.Status_Code;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model : aliased Files.Model.Window_Model;
      Paste : Files_Suite.Support.Guards.Paste_Guard (Model'Access);
      pragma Unreferenced (Paste);
      Load : Files.File_System.Directory_Load_Result;
      Step : Files.Operation_Results.Operation_Result;
      Status : Zlib.Status_Code;
      Created : Files.Types.String_Vectors.Vector;
      --  More items than one record a second covers in a batch this fast:
      --  every one after the first is left to the record the batch ends with.
      Count : constant := 12;

      function Leaf (Index : Positive) return String is
        ("item" & Character'Val (Character'Pos ('a') + Index - 1));
   begin
      for Extracting in Boolean loop
         Reset_Root;
         for Index in 1 .. Count loop
            Write_Binary_File (Join (Root, Leaf (Index) & ".txt"), Leaf (Index) & " bytes");
            if Extracting then
               Zlib.ZIP_File
                 (Join (Root, Leaf (Index) & ".txt"), Join (Root, Leaf (Index) & ".zip"), Leaf (Index) & ".txt",
                  Status => Status);
               Assert (Status = Zlib.Ok, "prepare archive " & Leaf (Index));
            end if;
         end loop;
         Load := Files_Suite.Listings.Load_Directory (Root, Settings);
         Files.Model.Initialize (Model, Root, Load.Items, Root);
         Files.Model.Jobs.Set_Background_Transfers (Model, True);
         Files.Operations.History.Testing.Clear_Undo (Model);
         Files.Model.Filtering.Set_Filter (Model, (if Extracting then ".zip" else ".txt"));
         Files.Model.Selection.Select_All_Visible (Model);
         --  In the window: the throttled records are counted in this process;
         --  the helper path of a batch's Undo is Test_Batch_Undo_Records'.
         Files.Model.Jobs.Set_Background_Transfers (Model, False);
         Step := Complete_Operation
           (Model, Settings, (if Extracting then Operation_Commands.Extract_Selected (Model, Settings)
                              else Operation_Commands.Duplicate_Selected (Model, Settings)), Expect_Helper => False);
         Await_View (Model, Settings);
         Files_Suite.Support.Assert_Equal
           (Step.Status, Files.Operation_Results.Operation_Success, "a large batch succeeds");
         Files_Suite.Support.Assert_Equal
           (Natural (Files.Model.History.Undo_Entries (Model).Length), 1, "a large batch records one Undo entry");
         Created := Files.Model.History.Undo_From_Paths (Model);
         Files_Suite.Support.Assert_Equal
           (Natural (Created.Length), Count, "the entry a large batch ends with covers every item");
         for Path of Created loop
            Assert (Ada.Directories.Exists (To_String (Path)), "every recorded output exists");
         end loop;
         Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings),
           Expect_Helper => False);
         Await_View (Model, Settings);
         Files_Suite.Support.Assert_Equal
           (Step.Status, Files.Operation_Results.Operation_Success, "one Undo reverses a large batch");
         for Path of Created loop
            Assert (not Ada.Directories.Exists (To_String (Path)), "one Undo removes every batch output");
         end loop;
         for Index in 1 .. Count loop
            Assert (Ada.Directories.Exists (Join (Root, Leaf (Index) & ".txt")), "the batch sources are kept");
         end loop;
      end loop;
   end Test_Batch_Undo_Covers_Every_Item;
