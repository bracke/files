with Files.Operations.History.Testing;
with Files.Model.Jobs;
with Files.Operations.History;
with Files_Suite.Listings;
with Files.Operation_Results;
with Files_Suite.Support.Guards;
separate (Files_Suite.Archives)
   procedure Test_Empty_Archive_Directories (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Zlib.Status_Code;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model : aliased Files.Model.Window_Model;
      Paste : Files_Suite.Support.Guards.Paste_Guard (Model'Access);
      pragma Unreferenced (Paste);
      Load : Files.File_System.Directory_Load_Result;
      Step : Files.Operation_Results.Operation_Result;
      Status : Zlib.Status_Code;
      Archive : Unbounded_String;
      Verify : constant String := Join (Root, "verify");
   begin
      for Background in Boolean loop
         for Format in Files.Operations.Archives.Archive_Format loop
            for Empty_Only in Boolean loop
               Reset_Root;
               Ada.Directories.Create_Path (Join (Join (Join (Root, "bag"), "empty"), "nested"));
               Ada.Directories.Create_Path (Join (Join (Root, "bag"), "other empty"));
               if not Empty_Only then
                  Write_Binary_File (Join (Join (Root, "bag"), "data.txt"), "payload bytes");
               end if;
               Load := Files_Suite.Listings.Load_Directory (Root, Settings);
               Files.Model.Initialize (Model, Root, Load.Items, Root);
               Files.Model.Jobs.Set_Background_Transfers (Model, True);
               Files.Operations.History.Testing.Clear_Undo (Model);
               Files.Model.Jobs.Set_Background_Transfers (Model, Background);
               Select_Name (Model, "bag");
               Step := Complete_Operation
                 (Model, Settings, Operation_Commands.Compress_Selected (Model, Settings, Format),
                   Expect_Helper => Background);
               Archive := To_Unbounded_String
                 (Join (Root, (if Format = Files.Operations.Archives.Zip_Archive then "bag.zip" else "bag.7z")));
               Assert (Step.Status = Files.Operation_Results.Operation_Success
                       and then Ada.Directories.Exists (To_String (Archive)),
                       "mixed and directory-only selections produce successful ZIP and 7z archives");
               Ada.Directories.Create_Directory (Verify);
               Zlib.Extract_Archive_File_To_Directory (To_String (Archive), Verify, "", Status);
               declare
                  Context : constant String :=
                    "round-trip extraction preserves every empty directory and file payload";
               begin
                  Assert (Status = Zlib.Ok, Context & ": extraction succeeds");
                  Assert (Ada.Directories.Exists (Join (Join (Join (Verify, "bag"), "empty"), "nested")),
                          Context & ": nested empty directory");
                  Assert (Ada.Directories.Exists (Join (Join (Verify, "bag"), "other empty")),
                          Context & ": other empty directory");
                  Assert (Empty_Only or else
                            File_Has_Bytes (Join (Join (Verify, "bag"), "data.txt"), "payload bytes"),
                          Context & ": file payload");
               end;
               Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings),
                 Expect_Helper => Background);
               Await_View (Model, Settings);
               Files_Suite.Support.Assert_Equal
                 (Step.Status,
                  Files.Operation_Results.Operation_Success,
                  "Undo removes the archive while preserving its source directories: status");
               Assert (not Ada.Directories.Exists (To_String (Archive)),
                       "Undo removes the archive while preserving its source directories: archive removed");
               Assert (Ada.Directories.Exists (Join (Join (Join (Root, "bag"), "empty"), "nested")),
                       "Undo removes the archive while preserving its source directories: sources kept");
            end loop;
         end loop;
      end loop;
   end Test_Empty_Archive_Directories;
