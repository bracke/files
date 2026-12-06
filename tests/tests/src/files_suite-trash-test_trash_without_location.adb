with Files.Operations.Trash;
with Files.File_System.Trash.Testing;
with Files.Model.Filtering;
with Files_Suite.Listings;
with Files.Operation_Results;
with Files.File_System.Testing;
with Files.Operations.Undo_Recording;
separate (Files_Suite.Trash)
   procedure Test_Trash_Without_Location (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Trash_Home : constant String := Root & "_xdg_data";
      Trash_File : constant String := Join (Join (Trash_Home, "Trash"), "files");

      procedure Check is
         Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
         Load     : Files.File_System.Directory_Load_Result;
         Model    : Files.Model.Window_Model;
         Result   : Files.Controller.Controller_Result;
      begin
         Ada.Environment_Variables.Clear ("HOME");
         Ada.Environment_Variables.Set ("XDG_DATA_HOME", Trash_Home);
         Ada.Environment_Variables.Set ("FILES_TRASH_BACKEND", "xdg");
         Write_File (Join (Root, "nowhere-a.txt"));
         Write_File (Join (Root, "nowhere-b.txt"));
         Load := Files_Suite.Listings.Load_Directory (Root, Settings);
         Files.Model.Initialize (Model, Root, Load.Items, Root);
         Files.Model.Filtering.Set_Filter (Model, "nowhere-");
         Files.Model.Selection.Select_Visible (Model, 1);
         Files.Model.Selection.Toggle_Visible_Selection (Model, 2);
         --  The Finder may take an item without saying where it put it:
         --  the batch still succeeds, with no Undo entry naming an empty
         --  path (which failed the whole Undo), and the user is told. The
         --  trash as its helper runs it, in this process: the withheld
         --  location is this process's hook, which a helper would not see.
         Files.File_System.Trash.Testing.Withhold_Trash_Location (True);
         begin
            Result.Operation := Files.Operations.Trash.Delete_Selected (Model, Settings);
         exception
            when others =>
               Files.File_System.Trash.Testing.Withhold_Trash_Location (False);
               raise;
         end;
         Files.File_System.Trash.Testing.Withhold_Trash_Location (False);
         Files_Suite.Support.Assert_Equal
           (Result.Operation.Status,
            Files.Operation_Results.Operation_Success,
            "a trash that keeps no location still trashes the selection");
         Assert (Ada.Directories.Exists (Join (Trash_File, "nowhere-a.txt"))
                 and then Ada.Directories.Exists (Join (Trash_File, "nowhere-b.txt")),
                 "both items are in the trash");
         Files_Suite.Support.Assert_Equal
           (Files.Model.Last_Error_Key (Model),
            "undo.partial",
            "the user is told those items cannot be undone");
         Assert (Files.Model.History.Undo_Entries (Model).Is_Empty,
                 "no Undo entry names an empty trashed path");
      end Check;
      package Recording renames Files.Operations.Undo_Recording;
   begin
      With_Trash_Environment (Check'Access);
      --  What a trash batch says: a missing Undo first (the batch has no
      --  entry, so "some cannot be undone" would send Undo to the one
      --  before it); an untracked item only over an Undo that is covered.
      Files_Suite.Support.Assert_Equal
        (Recording.Trash_Undo_Notice (Recording.Undo_Unavailable, Untracked => True), "undo.unavailable",
         "an unavailable Undo is said over an untracked item");
      Files_Suite.Support.Assert_Equal
        (Recording.Trash_Undo_Notice (Recording.Undo_Unavailable, Untracked => False), "undo.unavailable",
         "and on its own");
      Files_Suite.Support.Assert_Equal
        (Recording.Trash_Undo_Notice (Recording.Undo_Covered, Untracked => True), "undo.partial",
         "an untracked item is said over a covered Undo");
      Files_Suite.Support.Assert_Equal
        (Recording.Trash_Undo_Notice (Recording.Undo_Covered, Untracked => False), "",
         "and a covered batch with every item tracked says nothing");
   end Test_Trash_Without_Location;
