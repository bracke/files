with Files.Model.Folder_Sizes.Testing;
with Files.Controller.Operation_Commands;
with Files.Interaction.Testing;
with Files.Interaction;
with Files.Model.Filtering;
with Files.Model.Folder_Sizes;
with Files.Model.Jobs;
with Files.Model.Selection;
with Files.Folder_Size;
with Files.Jobs.Process;
with Files.Operation_Results;
with Files.Refresh;
with Files_Suite.Listings;
with Files_Suite.Operations_Support;
with Files_Suite.Support.Timing;
separate (Files_Suite.Settings)
   --  The Toggle Hidden Files command follows the hidden filter as every
   --  other settings change does (Controller.Follow_Listing_Settings), in a
   --  window (background transfers on, as the GUI always runs). Search
   --  results made with hidden files hidden never found them, so showing
   --  hidden files searches again, in the background, and the hidden
   --  matches appear -- inside hidden folders too; hiding them again takes
   --  the results in place, with nothing read; showing them once more
   --  searches again. A folder read again for it keeps its measured sizes.
   --  A notice showing when the toggle starts its read is cleared before
   --  the read starts, so the read lands once: not thrown away as stale and
   --  started again.
   procedure Test_Hidden_Toggle_Keeps_The_View (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Operation_Results.Operation_Status;
      Path        : constant String := Join (Root, "toggle.conf");
      Folder      : constant String := Join (Root, "folder");
      Plain       : constant String := Join (Folder, "conf.txt");
      Hidden_File : constant String := Join (Root, ".conf");
      Hidden_Deep : constant String := Join (Join (Root, ".cfg"), "conf.ini");
      Model       : Files.Model.Window_Model;
      Settings    : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Result      : Files.Interaction.Interaction_Result;

      function Background_Read return Boolean is
        (Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Model)));

      function Shown (Item : String) return Boolean is (Files.Model.Visible_Index_Of (Model, Item) /= 0);

      procedure Toggle is
      begin
         Files.Interaction.Testing.Execute_Command
           (Model, Settings, Path, Files.Commands.Toggle_Hidden_Files_Command, Result => Result);
      end Toggle;

      --  The window's poll brings the background read in.
      procedure Await_Read is
         Landed : Boolean := False;
      begin
         for Attempt in Files_Suite.Support.Timing.Polling loop
            Landed := Files.Refresh.Advance (Model, Settings) or else Landed;
            exit when not Background_Read;
         end loop;
         --  A read found stale is cancelled and owed: inactive, yet not shown.
         Assert (Landed and then not Background_Read and then not Files.Model.Refresh_Is_Owed (Model),
                 "the background read lands and replaces the listing");
      end Await_Read;

      procedure Measure_Folder is
         Measured : Files.Folder_Size.Measurement_Vectors.Vector;
      begin
         Measured.Append
           (Files.Folder_Size.Measurement'
              (Path   => To_Unbounded_String (Folder),
               Result => (Available => True, Total_Bytes => 7, File_Count => 1, Item_Count => 1, Capped => False),
               others => <>));
         Files.Model.Folder_Sizes.Testing.Note (Model, Measured);
      end Measure_Folder;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Folder);
      Ada.Directories.Create_Path (Join (Root, ".cfg"));
      Write_File (Plain);
      Write_File (Hidden_File);
      Write_File (Hidden_Deep);
      Assert (not Settings.Show_Hidden_Files, "hidden files start hidden");
      declare
         Load : constant Files.File_System.Directory_Load_Result :=
           Files_Suite.Listings.Load_Directory (Root, Settings);
      begin
         Files.Model.Initialize (Model, Root, Load.Items, Root);
      end;
      Files.Model.Filtering.Set_Filter (Model, "conf");
      Assert (Files.Controller.Operation_Commands.Run_Search (Model, Settings, Files.UI_Types.Search_Names).Status
              = Files.Operation_Results.Operation_Success,
              "the name search runs");
      Files.Model.Jobs.Set_Background_Transfers (Model, True);
      Assert (Shown (Plain) and then not Shown (Hidden_File) and then not Shown (Hidden_Deep),
              "a search with hidden files hidden finds only the plain match");

      --  Shown: searched again, the hidden matches appear -- with a notice
      --  showing, which the toggle clears before its read starts, so the
      --  search lands the first time.
      Files.Model.Set_Error (Model, "search.truncated");
      Toggle;
      Assert (Settings.Show_Hidden_Files, "hidden files are shown now");
      Assert (Ada.Directories.Exists (Path), "the toggle is written");
      Assert (Background_Read, "the results are searched again, in the background");
      declare
         Landed : Boolean := False;
      begin
         for Attempt in Files_Suite.Support.Timing.Polling loop
            Landed := Files.Refresh.Advance (Model, Settings);
            exit when Landed or else not Background_Read;
         end loop;
         Assert (Landed, "that one search lands");
         Assert (not Files.Model.Refresh_Is_Owed (Model) and then not Background_Read,
                 "it was not thrown away as stale and started again");
      end;
      Assert (Files.Model.Filtering.Search_Results_Are_Active (Model), "the search results stay shown");
      Assert (Shown (Plain) and then Shown (Hidden_File) and then Shown (Hidden_Deep),
              "the hidden matches appear, inside a hidden folder too");

      --  Hidden: taken in place, nothing read.
      Toggle;
      Assert (not Settings.Show_Hidden_Files, "hidden files are hidden again");
      Assert (not Background_Read, "hiding them reads nothing");
      Assert (Files.Model.Filtering.Search_Results_Are_Active (Model), "the results stay shown");
      Assert (Shown (Plain) and then not Shown (Hidden_File) and then not Shown (Hidden_Deep),
              "the hidden matches leave the view");

      --  Shown once more: searched again, and the results no longer hide
      --  what they hold.
      Toggle;
      Assert (Background_Read, "showing them again searches again");
      Await_Read;
      Assert (Shown (Hidden_File) and then Shown (Hidden_Deep), "the hidden matches are back");

      --  A folder is read again for it, its sizes kept.
      Files.Model.Filtering.Clear_Filter (Model);
      Toggle;
      Assert (not Settings.Show_Hidden_Files, "hidden files are hidden");
      Assert (Background_Read, "the folder is read again for it, in the background");
      Await_Read;
      Assert (not Files.Model.Filtering.Search_Results_Are_Active (Model)
              and then Shown (Folder) and then not Shown (Hidden_File),
              "the folder is listed, its hidden file left out");
      Select_Name (Model, "folder");
      Measure_Folder;
      Assert (Files.Model.Folder_Sizes.Cached_For (Model, Folder), "the selected folder's size is measured");
      Toggle;
      Assert (Settings.Show_Hidden_Files and then Background_Read, "showing them reads the folder again");
      Assert (Files.Model.Folder_Sizes.Cached_For (Model, Folder), "its measured sizes stay meanwhile");
      Await_Read;
      Assert (Shown (Hidden_File), "the hidden file is listed");
      Assert (Files.Model.Folder_Sizes.Cached_For (Model, Folder), "and after the read too");
      Files.Model.Selection.Clear (Model);

      --  Searched from inside a hidden folder, its results are no "match in
      --  a hidden folder below the root": hiding hidden files in place keeps
      --  them, and only what is hidden itself leaves.
      declare
         Inside     : constant String := Join (Root, ".cfg");
         Hidden_Bak : constant String := Join (Inside, ".conf.bak");
      begin
         Write_File (Hidden_Bak);
         Assert (Settings.Show_Hidden_Files, "hidden files are shown for the search inside");
         declare
            Load : constant Files.File_System.Directory_Load_Result :=
              Files_Suite.Listings.Load_Directory (Inside, Settings);
         begin
            Files.Model.Initialize (Model, Inside, Load.Items, Inside);
         end;
         --  As the GUI searches: in a helper, its results brought back.
         Files.Model.Jobs.Set_Background_Transfers (Model, True);
         Files.Model.Filtering.Set_Filter (Model, "conf");
         Assert (Files_Suite.Operations_Support.Complete_Operation
                   (Model, Settings,
                    Files.Controller.Operation_Commands.Run_Search (Model, Settings, Files.UI_Types.Search_Names))
                   .Status = Files.Operation_Results.Operation_Success,
                 "the name search runs inside the hidden folder, in a helper");
         --  The helper's results are shown as they are: nothing is read again.
         Assert (not Background_Read, "the helper's results are shown without a read");
         Assert (Shown (Hidden_Deep) and then Shown (Hidden_Bak), "the search inside finds both matches");
         Toggle;
         Assert (not Settings.Show_Hidden_Files and then not Background_Read,
                 "hiding them over those results reads nothing");
         Assert (Files.Model.Filtering.Search_Results_Are_Active (Model), "the results stay shown");
         Assert (Shown (Hidden_Deep), "a match whose only hidden folder is the search's root stays");
         Assert (not Shown (Hidden_Bak), "a match hidden itself leaves");
      end;
      Reset_Root;
   end Test_Hidden_Toggle_Keeps_The_View;
