with Files.Model.Jobs;
with Files.Model.Filtering;
with Files_Suite.Listings;
with Files.Operation_Results;
with Files.Commands.Status;
separate (Files_Suite.Search)
   procedure Test_Recursive_Search (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Search   : Files.File_System.Search.Recursive_Search_Result;
      Load     : Files.File_System.Directory_Load_Result;
      Model    : Files.Model.Window_Model;
      Routed   : Files.Controller.Controller_Result;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Join (Root, "search"));
      Ada.Directories.Create_Path (Join (Join (Root, "search"), "nested"));
      Write_File (Join (Join (Root, "search"), "alpha-match.txt"), "alpha");
      Write_File (Join (Join (Join (Root, "search"), "nested"), "beta-match.txt"), "beta");
      Write_File (Join (Join (Root, "search"), "skip.txt"), "skip");

      Search := Files_Suite.Listings.Search_Names (Join (Root, "search"), "MATCH", Settings);
      Assert (Search.Success, "recursive search succeeds");
      Files_Suite.Support.Assert_Equal (Natural (Search.Items.Length), 2, "recursive search finds nested matches");
      Files_Suite.Support.Assert_Equal
        (To_String (Search.Items.Element (1).Name),
         "alpha-match.txt",
         "recursive search preserves deterministic parent order");
      Files_Suite.Support.Assert_Equal
        (To_String (Search.Items.Element (2).Name),
         "beta-match.txt",
         "recursive search descends into child directories");

      Search := Files_Suite.Listings.Search_Names (Join (Root, "search"), "match", Settings, Max_Items => 1);
      Files_Suite.Support.Assert_Equal (Natural (Search.Items.Length), 1, "recursive search respects result limits");

      Load := Files_Suite.Listings.Load_Directory (Join (Root, "search"), Settings);
      Files.Model.Initialize (Model, Join (Root, "search"), Load.Items, Root);
      --  As the window runs: its search through a helper, its reads in the
      --  background.
      Files.Model.Jobs.Set_Background_Transfers (Model, True);
      Assert
        (not Files.Commands.Status.Is_Enabled (Files.Commands.Search_Recursive_Command, Model),
         "recursive search command is disabled without filter text");
      Files.Model.Filtering.Set_Filter (Model, "match");
      Assert
        (Files.Commands.Status.Is_Enabled (Files.Commands.Search_Recursive_Command, Model),
         "recursive search command is enabled with filter text");
      Routed :=
        Files.Controller.Execute_Non_Settings_Command (Files.Commands.Search_Recursive_Command, Model, Settings);
      Routed.Operation := Complete_Operation (Model, Settings, Routed.Operation);
      Files_Suite.Support.Assert_Equal
        (Routed.Command,
         Files.Commands.Search_Recursive_Command,
         "recursive search routes through command registry");
      Files_Suite.Support.Assert_Equal
        (Routed.Operation.Status,
         Files.Operation_Results.Operation_Success,
         "recursive search command succeeds");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Item_Count (Model),
         2,
         "recursive search command loads nested result items");
      Files_Suite.Support.Assert_Equal
        (To_String (Files.Model.Visible_Item (Model, 2).Name),
         "beta-match.txt",
         "recursive search command exposes nested matches in the model");
      Routed := Files.Controller.Execute_Non_Settings_Command
        (Files.Commands.Refresh_Directory_Command, Model, Settings);
      Files_Suite.Support.Assert_Equal
        (Routed.Operation.Status,
         Files.Operation_Results.Operation_Success,
         "refresh restores direct listing");
      Await_Replaced (Model, Settings, "the folder listed again");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Item_Count (Model),
         3,
         "refresh after recursive search reloads direct children");
   end Test_Recursive_Search;
