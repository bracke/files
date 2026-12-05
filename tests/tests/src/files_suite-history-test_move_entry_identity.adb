with Files.Operations.History.Testing;
with Files.Model.Jobs;
with Files.Operations.Paste.Testing;
with Files.Operations.Editing;
with Files.Operations.History;
with Files.Operations.Paste;
with Files.File_System_Types;
with Files_Suite.Listings;
with Files.Operation_Results;
with Files_Suite.Support.Guards;
with Files_Suite.Support.Disk;
with Files_Suite.Support.Models;
separate (Files_Suite.History)
   procedure Test_Move_Entry_Identity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model : aliased Files.Model.Window_Model;
      Paste : Files_Suite.Support.Guards.Paste_Guard (Model'Access);
      pragma Unreferenced (Paste);
      Load : Files.File_System.Directory_Load_Result;
      Step : Files.Operation_Results.Operation_Result;
      Mutation : Files.File_System.Mutation_Result;
      Source : constant String := Join (Root, "original");
      Dest : constant String := Join (Root, "renamed");
      Saved : constant String := Join (Root, "saved-original");
      Link_Target : constant String := Join (Root, "link-target");
      Actions : Files.Paste.Resolved_Action_Vectors.Vector;

      procedure Replace_And_Refuse (Path : String; Forward : Boolean) is
      begin
         Assert (Hostkit.Fs.Move_No_Replace (Path, Saved), "retain the owned history entry");
         Write_Binary_File (Path, "unrelated replacement");
         Step := Complete_Operation (Model, Settings,
           (if Forward then Operation_Commands.Redo_Last (Model, Settings)
            else Operation_Commands.Undo_Last (Model, Settings)),
              Expect_Helper => Files.Model.Jobs.Background_Transfers (Model));
         Await_View (Model, Settings);
         Assert (Step.Status = Files.Operation_Results.Operation_Failed
                 and then File_Is (Path, "unrelated replacement"), "history refuses to move a replacement");
         Mutation := Files.File_System.Delete_Permanently (Path);
         Assert (Mutation.Success and then Hostkit.Fs.Move_No_Replace (Saved, Path), "restore the owned history entry");
      end Replace_And_Refuse;
      --  One kind (1 a file, 2 a folder, 3 a link) moved by a paste or a
      --  rename; a host that makes no link skips that kind alone.
      procedure Exercise (Background : Boolean; Paste_Move : Boolean; Kind : Positive) is
      begin
         Reset_Root;
         Write_Binary_File (Link_Target, "target bytes");
         case Kind is
            when 1 => Write_Binary_File (Source, "owned bytes");
            when 2 =>
               Ada.Directories.Create_Directory (Source);
               Write_Binary_File (Join (Source, "child"), "owned bytes");
            when others =>
               if not Hostkit.Fs.Create_Link (Link_Target, Source) then
                  Files_Suite.Support.Disk.Link_Not_Made ("Test_Move_Entry_Identity");
                  return;
               end if;
         end case;
         Load := Files_Suite.Listings.Load_Directory (Root, Settings);
         Files.Model.Initialize (Model, Root, Load.Items, Root);
         Files.Model.Jobs.Set_Background_Transfers (Model, True);
         Files.Operations.History.Testing.Clear_Undo (Model);
         Files.Model.Jobs.Set_Background_Transfers (Model, Background);
         if Paste_Move then
            Actions.Clear;
            Actions.Append (Files.Paste.Resolved_Action'
              (To_Unbounded_String (Source), To_Unbounded_String (Dest), False, False));
            Files.Operations.Paste.Testing.Begin_Paste_Execution
              (Model, Actions, Files.File_System_Types.Drop_Move,
               False);
            Step := Files.Job_Drivers.Foreground.Advance (Model, Settings, 1);
         else
            Select_Name (Model, "original");
            Files_Suite.Support.Models.Run_Command (Files.Commands.Rename_Selected_Items_Command, Model);
            Files.Model.Rename.Set_Text (Model, "renamed");
            Step := Files.Operations.Editing.Commit_Rename (Model, Settings);
         end if;
         --  A rename runs in the window; a move's helper may end within
         --  its first step.
         Step := Complete_Operation (Model, Settings, Step, Expect_Helper => False);
         Await_View (Model, Settings);
         Files_Suite.Support.Assert_Equal
           (Step.Status,
            Files.Operation_Results.Operation_Success,
            "the initial history move succeeds");
         Replace_And_Refuse (Dest, False);
         Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings),
           Expect_Helper => Files.Model.Jobs.Background_Transfers (Model));
         Await_View (Model, Settings);
         Files_Suite.Support.Assert_Equal
           (Step.Status,
            Files.Operation_Results.Operation_Success,
            "Undo can retry the restored entry");
         Replace_And_Refuse (Source, True);
         Step := Complete_Operation (Model, Settings, Operation_Commands.Redo_Last (Model, Settings),
           Expect_Helper => Files.Model.Jobs.Background_Transfers (Model));
         Await_View (Model, Settings);
         Files_Suite.Support.Assert_Equal
           (Step.Status,
            Files.Operation_Results.Operation_Success,
            "Redo can retry the restored entry");
         --  A vanished source and an unrelated target are not evidence
         --  that the history transition already completed.
         Assert (Hostkit.Fs.Move_No_Replace (Dest, Saved), "remove the owned source pathname");
         Write_Binary_File (Source, "unrelated target");
         Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings),
           Expect_Helper => Files.Model.Jobs.Background_Transfers (Model));
         Await_View (Model, Settings);
         Files_Suite.Support.Assert_Equal
           (Step.Status,
            Files.Operation_Results.Operation_Failed,
            "history cannot mark an unrelated existing target as already moved: status");
         Assert (Files.Model.History.Undo_Available (Model),
                 "history cannot mark an unrelated existing target as already moved: Undo retained");
         Assert (File_Is (Source, "unrelated target"),
                 "history cannot mark an unrelated existing target as already moved: target kept");
      end Exercise;

   begin
      for Background in Boolean loop
         for Paste_Move in Boolean loop
            for Kind in 1 .. 3 loop
               Exercise (Background, Paste_Move, Kind);
            end loop;
         end loop;
      end loop;
   end Test_Move_Entry_Identity;
