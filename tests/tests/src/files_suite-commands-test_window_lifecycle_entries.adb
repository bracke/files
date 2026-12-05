with Files.Model.Jobs;
with Files.Model.Tree_Panel;
separate (Files_Suite.Commands)
   --  The event loop sets a window up and reports a transport it could not
   --  recover through the controller: a window opened runs its transfers,
   --  operations and reads in the background and reads its tree's children
   --  on the worker, and an unsafe transport is said on the error line,
   --  which moves the revision a cached snapshot is checked against -- so
   --  the window draws it without invalidating its caches by hand.
   procedure Test_Window_Lifecycle_Entries (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Model : Files.Model.Window_Model;
   begin
      --  A model as Initialize makes it (the suite's Sample_Model is set up as
      --  a window runs, in the background).
      Files.Model.Initialize (Model, Root, Sample_Items, "/home/test");
      Assert (not Files.Model.Jobs.Background_Transfers (Model)
              and then not Files.Model.Tree_Panel.Loads_In_Background (Model),
              "a model starts working in place");
      Files.Controller.Open_Window (Model);
      Assert (Files.Model.Jobs.Background_Transfers (Model), "a window opened runs its work in the background");
      Assert (Files.Model.Tree_Panel.Loads_In_Background (Model), "and reads its tree's children on the worker");

      declare
         Revision : constant Natural := Files.Model.Revision (Model);
      begin
         Files.Controller.Report_Unsafe_Transport (Model);
         Files_Suite.Support.Assert_Equal
           (Files.Model.Last_Error_Key (Model), "error.recovery.unsafe_transport", "the unsafe transport is said");
         Assert (Files.Model.Revision (Model) /= Revision,
                 "and the revision a cached snapshot is checked against moves, so the frame shows it");
      end;
   end Test_Window_Lifecycle_Entries;
