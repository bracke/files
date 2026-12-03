with Files.Operations.History.Testing;
with Files.Model.Jobs;
with Files.Operations.Paste.Testing;
with Files.Operations.History;
with Files.Operations.Paste;
with Files.File_System_Types;
with Files_Suite.Listings;
with Files.Operation_Results;
with Files_Suite.Support.Guards;
separate (Files_Suite.Transfer)
   procedure Test_Transfer_Result_Recovery (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Source : constant String := Join (Join (Root, "inbox"), "entry");
      Dest : constant String := Join (Root, "entry");
      Model : aliased Files.Model.Window_Model;
      Paste : Files_Suite.Support.Guards.Paste_Guard (Model'Access);
      pragma Unreferenced (Paste);
      Load : Files.File_System.Directory_Load_Result;
      Step : Files.Operation_Results.Operation_Result;
      Mutation : Files.File_System.Mutation_Result;
      Actions : Files.Paste.Resolved_Action_Vectors.Vector;
      --  Restores what the test changes, on failure too.
      Environment : Files_Suite.Support.Guards.Environment_Guard;
   begin
      for Mode in Files.File_System_Types.Drop_Import_Mode loop
         for Replaced in Boolean loop
            for Fault in 1 .. 4 loop
               Reset_Root;
               Ada.Directories.Create_Directory (Join (Root, "inbox"));
               Write_Binary_File (Source, "source bytes");
               if Replaced then
                  Write_Binary_File (Dest, "original destination");
               end if;
               Load := Files_Suite.Listings.Load_Directory (Root, Settings);
               Files.Model.Initialize (Model, Root, Load.Items, Root);
               Files.Operations.History.Testing.Clear_Undo (Model);
               Files.Model.Jobs.Set_Background_Transfers (Model, True);
               Actions.Clear;
               Actions.Append (Files.Paste.Resolved_Action'
                 (To_Unbounded_String (Source), To_Unbounded_String (Dest), False, Replaced));
               Files_Suite.Support.Guards.Save (Environment, "FILES_TEST_TRANSFER_RESULT_LOSS");
               Ada.Environment_Variables.Set ("FILES_TEST_TRANSFER_RESULT_LOSS",
                 (case Fault is when 1 => "missing", when 2 => "checkpoint", when 3 => "journal",
                  when others => "replacement"));
               Files.Operations.Paste.Testing.Begin_Paste_Execution (Model, Actions, Mode, False);
               Step := Complete_Operation
                 (Model, Settings, Files.Job_Drivers.Foreground.Advance (Model, Settings, 1));
               Await_Scheduled_Read (Model, Settings, "transfer result recovery");
               Assert
                 (Step.Status = Files.Operation_Results.Operation_Failed
                  and then Files.Model.History.Undo_Available (Model),
                       "an unavailable helper result reports failure but retains committed paste history: "
                       & Files.File_System_Types.Drop_Import_Mode'Image (Mode) & Boolean'Image (Replaced)
                       & Integer'Image (Fault)
                       & " status=" & Files.Operation_Results.Operation_Status'Image (Step.Status)
                       & " error=" & To_String (Step.Error_Key)
                       & " undo=" & Boolean'Image (Files.Model.History.Undo_Available (Model)));
               Files_Suite.Support.Assert_Equal
                 (Ada.Directories.Exists (Source),
                  (Mode = Files.File_System_Types.Drop_Copy),
                  "recovery recognizes whether the source move committed");
               if Fault = 4 then
                  Assert (Files.Model.History.Undo_Entries (Model).Last_Element.Items.First_Element.Identity
                          = Files.File_Identities.Token (Dest & "-saved"),
                          "recovery retains the published identity without recapturing a replacement");
                  Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings));
                  Await_Scheduled_Read (Model, Settings, "transfer result recovery");
                  Assert (Step.Status = Files.Operation_Results.Operation_Failed
                          and then File_Has_Bytes (Dest, "unrelated replacement"),
                          "recovered history preserves an unrelated destination replacement");
                  Mutation := Files.File_System.Delete_Permanently (Dest);
                  Assert (Mutation.Success and then Hostkit.Fs.Move_No_Replace (Dest & "-saved", Dest),
                          "restore the published paste entry");
               end if;
               --  The fault is over: put the variable back now, not at scope exit.
               Files_Suite.Support.Guards.Finalize (Environment);
               Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings));
               Await_Scheduled_Read (Model, Settings, "transfer result recovery");
               Assert (Step.Status = Files.Operation_Results.Operation_Success
                       and then File_Is (Source, "source bytes"),
                       "Undo reverses a committed paste recovered without its final helper result");
               if Replaced then
                  Assert (File_Is (Dest, "original destination"),
                          "recovered Undo restores the replacement backup");
               else
                  Assert (not Ada.Directories.Exists (Dest), "recovered Undo vacates the published destination");
               end if;
            end loop;
         end loop;
      end loop;
   end Test_Transfer_Result_Recovery;
