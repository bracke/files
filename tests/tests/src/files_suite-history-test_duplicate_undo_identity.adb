with Files.File_System.Transfer.Testing;
with Files.Operations.History.Testing;
with Files.Model.Jobs;
with Files.Operations.History;
with Files.File_System.Transfer;
with Files_Suite.Listings;
with Files.Operation_Results;
with Files_Suite.Support.Guards;
with Files_Suite.Support.Disk;
separate (Files_Suite.History)
   procedure Test_Duplicate_Undo_Identity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model : aliased Files.Model.Window_Model;
      Paste : Files_Suite.Support.Guards.Paste_Guard (Model'Access);
      pragma Unreferenced (Paste);
      Load : Files.File_System.Directory_Load_Result;
      Step : Files.Operation_Results.Operation_Result;
      Mutation : Files.File_System.Mutation_Result;
      Source : constant String := Join (Root, "original");
      Dest : constant String := Join (Root, "original (copy)");
      Old_Dest : constant String := Join (Root, "old-copy");
      Target : constant String := Join (Root, "target");
      Old_Token : Unbounded_String;
      --  One kind (1 a file, 2 a folder, 3 a link) duplicated in the foreground
      --  or the background; a host that makes no link skips that kind alone.
      procedure Exercise (Background : Boolean; Kind : Positive) is
      begin
         Reset_Root;
         Write_Binary_File (Target, "target bytes");
         case Kind is
            when 1 => Write_Binary_File (Source, "same bytes");
            when 2 =>
               Ada.Directories.Create_Directory (Source);
               Write_Binary_File (Join (Source, "child"), "same bytes");
               GNAT.OS_Lib.Set_File_Last_Modify_Time_Stamp
                 (Source, GNAT.OS_Lib.GM_Time_Of (2022, 3, 4, 5, 6, 8));
            when others =>
               if not Hostkit.Fs.Create_Link (Target, Source) then
                  Files_Suite.Support.Disk.Link_Not_Made ("Test_Duplicate_Undo_Identity");
                  return;
               end if;
         end case;
         Load := Files_Suite.Listings.Load_Directory (Root, Settings);
         Files.Model.Initialize (Model, Root, Load.Items, Root);
         Files.Model.Jobs.Set_Background_Transfers (Model, True);
         Files.Operations.History.Testing.Clear_Undo (Model);
         Files.Model.Jobs.Set_Background_Transfers (Model, Background);
         Select_Name (Model, "original");
         Step := Complete_Operation (Model, Settings, Operation_Commands.Duplicate_Selected (Model, Settings),
           Expect_Helper => Background);
         Await_View (Model, Settings);
         Old_Token := To_Unbounded_String (Files.File_Identities.Token (Dest));
         Assert (Length (Old_Token) > 0, "record a non-following entry identity");
         if Kind = 2 then
            Write_Binary_File (Join (Dest, "user-added"), "new user bytes");
            Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings),
              Expect_Helper => Background);
            Await_View (Model, Settings);
            declare
               Context : constant String :=
                 "Undo refuses a copied directory after a user adds a child and retains the complete tree";
            begin
               Files_Suite.Support.Assert_Equal
                 (Step.Status, Files.Operation_Results.Operation_Failed, Context & ": status");
               Assert (Files.Model.History.Undo_Available (Model), Context & ": Undo retained");
               Assert (File_Has_Bytes (Join (Dest, "child"), "same bytes"), Context & ": copied child kept");
               Assert (File_Has_Bytes (Join (Dest, "user-added"), "new user bytes"), Context & ": user child kept");
            end;
            Ada.Directories.Delete_File (Join (Dest, "user-added"));
            GNAT.OS_Lib.Set_File_Last_Modify_Time_Stamp
              (Dest, GNAT.OS_Lib.GM_Time_Of (2022, 3, 4, 5, 6, 8));
         end if;
         Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings),
           Expect_Helper => Background);
         Await_View (Model, Settings);
         Assert (Step.Status = Files.Operation_Results.Operation_Success
                 and then not (Ada.Directories.Exists (Dest) or else Hostkit.Fs.Is_Link (Dest)),
                 "Undo removes the entry it created");
         Step := Complete_Operation (Model, Settings, Operation_Commands.Redo_Last (Model, Settings),
           Expect_Helper => Background);
         Await_View (Model, Settings);
         Files_Suite.Support.Assert_Equal
           (Step.Status,
            Files.Operation_Results.Operation_Success,
            "Redo republishes the entry");
         Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings),
           Expect_Helper => Background);
         Await_View (Model, Settings);
         Files_Suite.Support.Assert_Equal
           (Step.Status,
            Files.Operation_Results.Operation_Success,
            "Undo uses the new identity recorded by Redo");
         Files_Suite.Support.Discard
           (Complete_Operation (Model, Settings, Operation_Commands.Redo_Last (Model, Settings),
             Expect_Helper => Background));
         Await_View (Model, Settings);
         Assert (Hostkit.Fs.Move_No_Replace (Dest, Old_Dest), "retain the original inode at another path");
         Mutation := Files.File_System.Transfer.Testing.Copy_Tree (Source, Dest);
         Assert (Mutation.Success, "replace the pathname with an identical but unrelated entry");
         Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings),
           Expect_Helper => Background);
         Await_View (Model, Settings);
         Files_Suite.Support.Assert_Equal
           (Step.Status,
            Files.Operation_Results.Operation_Failed,
            "Undo refuses a replacement even when its contents and link target are identical: status");
         Assert (Files.Model.History.Undo_Available (Model),
                 "Undo refuses a replacement even when its contents and link target are identical: Undo retained");
         Assert (Ada.Directories.Exists (Dest) or else Hostkit.Fs.Is_Link (Dest),
                 "Undo refuses a replacement even when its contents and link target are identical: "
                 & "replacement kept");
         Mutation := Files.File_System.Delete_Permanently (Dest);
         Assert (Mutation.Success and then Hostkit.Fs.Move_No_Replace (Old_Dest, Dest),
                 "put the owned entry back so the action can be retried");
         Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings),
           Expect_Helper => Background);
         Await_View (Model, Settings);
         Assert
           (Step.Status = Files.Operation_Results.Operation_Success
            and then not Files.Model.History.Undo_Available (Model),
                 "a refused Undo remains retryable when its owned entry is restored");
      end Exercise;

   begin
      for Background in Boolean loop
         for Kind in 1 .. 3 loop
            Exercise (Background, Kind);
         end loop;
      end loop;
   end Test_Duplicate_Undo_Identity;
