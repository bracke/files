with Files_Suite.Support.Disk;
with Files.Operations.History.Testing;
with Files.Model.Jobs;
with Files.Operations.Paste.Testing;
with Files.Operations.History;
with Files.Operations.Paste;
with Files.File_System_Types;
with Files_Suite.Listings;
with Files.Operation_Results;
with Files.Job_Drivers.Foreground;
with Files_Suite.Volumes;
with Files_Suite.Support.Guards;
separate (Files_Suite.Transfer)
   procedure Test_Move_Ownership (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      function Supplementary_Group return Interfaces.C.long_long
        with Import, Convention => C, External_Name => "files_test_supplementary_group";
      function Set_Group (Path : System.Address) return Interfaces.C.int
        with Import, Convention => C, External_Name => "files_test_set_copy_group";
      function Entry_Group (Path : System.Address) return Interfaces.C.long_long
        with Import, Convention => C, External_Name => "files_test_entry_group";
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Source : constant String := Join (Root, "source");
      Remote : Files_Suite.Volumes.Remote_Directory;
      Expected : Interfaces.C.long_long;
      Model : aliased Files.Model.Window_Model;
      Paste : Files_Suite.Support.Guards.Paste_Guard (Model'Access);
      Load : Files.File_System.Directory_Load_Result;
      Step : Files.Operation_Results.Operation_Result;
      Actions : Files.Paste.Resolved_Action_Vectors.Vector;
      procedure Cleanup is
      begin
         Files_Suite.Support.Guards.Release (Paste);
      end Cleanup;
      procedure Prepare (Path : String) is
         Name : aliased Interfaces.C.char_array := Interfaces.C.To_C (Path);
      begin
         Assert (Set_Group (Name'Address) = 1, "set a permitted supplementary owning group");
      end Prepare;
      procedure Check (Path : String) is
         Name : aliased Interfaces.C.char_array := Interfaces.C.To_C (Path);
      begin
         Assert (Entry_Group (Name'Address) = Expected, "preserve the owning group without following links");
      end Check;
   begin
      if Hostkit.Host.Current /= Hostkit.Host.Linux then
         Files_Suite.Support.Skip
           ("Test_Move_Ownership",
            (if Hostkit.Host.Current = Hostkit.Host.Windows
             then "no POSIX owning groups here"
             else "the owning-group fixture is Linux-only C"));
         return;
      end if;
      Expected := Supplementary_Group;
      if Expected < 0 then
         Files_Suite.Support.Skip ("Test_Move_Ownership", "needs a supplementary group to hand the files to");
         return;
      end if;
      Remote.Create ("files-test-move-ownership-");
      if Remote.Path = "" then
         Files_Suite.Support.Skip ("Test_Move_Ownership", Files_Suite.Volumes.No_Other_Volume);
         return;
      end if;
      for Background in Boolean loop
         Reset_Root;
         Ada.Directories.Create_Directory (Source);
         Write_Binary_File (Join (Source, "child"), "group protected bytes");
         if not Hostkit.Fs.Create_Link ("child", Join (Source, "link")) then
            Cleanup;
            Files_Suite.Support.Disk.Link_Not_Made ("Test_Move_Ownership");
            return;
         end if;
         Prepare (Source);
         Prepare (Join (Source, "child"));
         Prepare (Join (Source, "link"));
         Load := Files_Suite.Listings.Load_Directory (Root, Settings);
         Files.Model.Initialize (Model, Root, Load.Items, Root);
         Files.Model.Jobs.Set_Background_Transfers (Model, True);
         Files.Operations.History.Testing.Clear_Undo (Model);
         Files.Model.Jobs.Set_Background_Transfers (Model, Background);
         Actions.Clear;
         Actions.Append (Files.Paste.Resolved_Action'
           (To_Unbounded_String (Source), To_Unbounded_String (Join (Remote.Path, "source")), False, False));
         Files.Operations.Paste.Testing.Begin_Paste_Execution
           (Model, Actions, Files.File_System_Types.Drop_Move, False);
         Step := Complete_Operation (Model, Settings, Files.Job_Drivers.Foreground.Advance (Model, Settings, 1),
           Expect_Helper => Background);
         Await_View (Model, Settings);
         Files_Suite.Support.Assert_Equal
           (Step.Status,
            Files.Operation_Results.Operation_Success,
            "move the ownership tree across filesystems");
         for Cycle in 1 .. 2 loop
            Check (Join (Remote.Path, "source"));
            Check (Join (Remote.Path, "source/child"));
            Check (Join (Remote.Path, "source/link"));
            Step := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings),
              Expect_Helper => Background);
            Await_View (Model, Settings);
            Files_Suite.Support.Assert_Equal
              (Step.Status,
               Files.Operation_Results.Operation_Success,
               "Undo the ownership-preserving move");
            Check (Source);
            Check (Join (Source, "child"));
            Check (Join (Source, "link"));
            Step := Complete_Operation (Model, Settings, Operation_Commands.Redo_Last (Model, Settings),
              Expect_Helper => Background);
            Await_View (Model, Settings);
            Files_Suite.Support.Assert_Equal
              (Step.Status,
               Files.Operation_Results.Operation_Success,
               "Redo the ownership-preserving move");
         end loop;
         Project_Tools.Files.Delete_Tree (Join (Remote.Path, "source"));
      end loop;
      Cleanup;
   exception
      when others => Cleanup; raise;
   end Test_Move_Ownership;
