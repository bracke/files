with Files.Item_Lists;
with Files.Items;
with Files.Commands.Status;
with Files.Controller.Operation_Commands;
with Files.Model.Filtering;
with Files.Model.Jobs;
with Files.Operation_Results;
with Files_Suite.Listings;
separate (Files_Suite.Commands)
   procedure Test_Open_Containing_Folder_Command (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Sub      : constant String := Join (Root, "sub");
      Items    : Files.Items.Item_Vectors.Vector;
      Model    : Files.Model.Window_Model;
      Result   : Files.Controller.Controller_Result;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Sub);
      Write_File (Join (Sub, "found.txt"));

      --  A recursive-search-style model: the current directory is Root, but the
      --  single result item lives in Root/sub.
      Items.Append (Files.Item_Lists.Make_Item (Sub, "found.txt", Files.Types.Regular_File_Item, "text/plain"));
      Files.Model.Initialize (Model, Root, Items, Root);

      --  Disabled without a selection, enabled with a single result selected.
      Assert
        (not Files.Commands.Status.Is_Enabled (Files.Commands.Open_Containing_Folder_Command, Model),
         "reveal is disabled with no selection");
      Select_Name (Model, "found.txt");
      Assert
        (Files.Commands.Status.Is_Enabled (Files.Commands.Open_Containing_Folder_Command, Model),
         "reveal is enabled for a single selected result");

      Result :=
        Files.Controller.Execute_Non_Settings_Command (Files.Commands.Open_Containing_Folder_Command, Model, Settings);
      Files_Suite.Support.Assert_Equal
        (Result.Command,
         Files.Commands.Open_Containing_Folder_Command,
         "reveal reports its command");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Current_Path (Model),
         Ada.Directories.Full_Name (Sub),
         "reveal navigates to the item's containing folder");
      Assert
        (Files.Model.Selection.Selected_Count (Model) = 1
           and then To_String (Files.Model.Selection.Selected_Items (Model).First_Element.Name) = "found.txt",
         "reveal selects the item in its containing folder");

      --  Search results rooted at the folder that holds a match are not that
      --  folder's listing: revealing the match opens the folder, selecting it.
      declare
         Load     : constant Files.File_System.Directory_Load_Result :=
           Files_Suite.Listings.Load_Directory (Root, Settings);
         Searched : Files.Operation_Results.Operation_Result;
      begin
         Write_File (Join (Root, "found-at-top.txt"));
         Files.Model.Initialize (Model, Root, Load.Items, Root);
         Files.Model.Filtering.Set_Filter (Model, "found");
         Searched := Files.Controller.Operation_Commands.Run_Search (Model, Settings, Files.UI_Types.Search_Names);
         Assert (Searched.Status = Files.Operation_Results.Operation_Success
                 and then Files.Model.Filtering.Search_Results_Are_Active (Model),
                 "the search's results are shown");
         --  In the window, as it runs its work.
         Files.Model.Jobs.Set_Background_Transfers (Model, True);
         Select_Name (Model, "found-at-top.txt");
         Result :=
           Files.Controller.Execute_Non_Settings_Command
             (Files.Commands.Open_Containing_Folder_Command, Model, Settings);
         Assert (not Files.Model.Filtering.Search_Results_Are_Active (Model),
                 "revealing a match at the search's root leaves the results for the folder");
         Files_Suite.Support.Assert_Equal
           (Files.Model.Current_Path (Model), Ada.Directories.Full_Name (Root), "the folder the match is in is shown");
         Assert (Files.Model.Selection.Selected_Count (Model) = 1
                   and then To_String (Files.Model.Selection.Selected_Items (Model).First_Element.Name)
                     = "found-at-top.txt",
                 "with the match selected");
      end;
   end Test_Open_Containing_Folder_Command;
