with Files.Operations.History.Testing;
with Files.Model.Jobs;
with Files.Operations.History;
with Files.Operations.Paste;
with Files.File_System_Types;
with Files_Suite.Listings;
with Files.Operation_Results;
with Files_Suite.Support.Guards;
separate (Files_Suite.Operations)
   procedure Test_Paste_Read_Only_Cause (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Environment : Files_Suite.Support.Guards.Environment_Guard;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model : aliased Files.Model.Window_Model;
      Paste : Files_Suite.Support.Guards.Paste_Guard (Model'Access);
      pragma Unreferenced (Paste);
      Load : Files.File_System.Directory_Load_Result;
      Step : Files.Operation_Results.Operation_Result;
      Sources : Files.Types.String_Vectors.Vector;
      Source : constant String := Join (Root, "source.txt");
      Locked : constant String := Join (Root, "locked");
   begin
      Environment.Save ("XDG_DATA_HOME");
      for Background in Boolean loop
         Reset_Root;
         Ada.Environment_Variables.Set ("XDG_DATA_HOME", Join (Root, "xdg"));
         Write_Binary_File (Source, "source bytes");
         Ada.Directories.Create_Directory (Locked);
         Load := Files_Suite.Listings.Load_Directory (Locked, Settings);
         Files.Model.Initialize (Model, Locked, Load.Items, Root);
         Files.Operations.History.Testing.Clear_Undo (Model);
         Files.Model.Jobs.Set_Background_Transfers (Model, Background);
         if not Lock_Directory (Locked) then
            Unlock_Directory (Locked);
            Files_Suite.Support.Skip
              ("Test_Paste_Read_Only_Cause", "a read-only directory does not refuse writes here");
            return;
         end if;
         Sources.Clear;
         Sources.Append (To_Unbounded_String (Source));
         Step :=
           Files.Operations.Paste.Begin_Paste (Model, Settings, Sources, Files.File_System_Types.Drop_Copy, False);
         Step := Complete_Operation (Model, Settings, Step, Expect_Helper => Background);
         Await_View (Model, Settings);
         Unlock_Directory (Locked);
         Assert (Step.Status = Files.Operation_Results.Operation_Failed, "a paste into a read-only folder fails");
         Assert_Equal
           (To_String (Step.Error_Key), "error.io.denied",
            (if Background then "a helper's" else "a foreground") & " refused paste says permission was denied");
         Assert (not Ada.Directories.Exists (Join (Locked, "source.txt"))
                 and then File_Is (Source, "source bytes"),
                 "the refused paste adds nothing and keeps its source");
      end loop;
   exception
      when others =>
         Unlock_Directory (Locked);
         raise;
   end Test_Paste_Read_Only_Cause;
