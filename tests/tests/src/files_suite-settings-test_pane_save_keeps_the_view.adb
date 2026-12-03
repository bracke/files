with Files.Model.Folder_Sizes.Testing;
with Files.Interaction.Testing;
with Files.Interaction;
with Files.Overlays.Settings_Form;
with Files.Model.Filtering;
with Files.Model.Folder_Sizes;
with Files.Model.Jobs;
with Files.Model.Selection;
with Files.Folder_Size;
with Files.Jobs.Process;
with Files_Suite.Listings;
with Files.Refresh;
with Files_Suite.Support.Timing;
separate (Files_Suite.Settings)
   --  Saving in the settings pane changes the view only as far as the
   --  saved settings say -- as another window's change does: in a window
   --  (background transfers on, as the GUI always runs) a save that touches
   --  nothing listed reads nothing again, search results take hidden files
   --  hidden in place and are searched again when they are shown (a search
   --  with them hidden never found them), and a folder read again for the
   --  hidden filter keeps its measured folder sizes.
   procedure Test_Pane_Save_Keeps_The_View (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Path     : constant String := Join (Root, "pane.conf");
      Folder   : constant String := Join (Root, "folder");
      Model    : Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Result   : Files.Interaction.Interaction_Result;

      function Background_Read return Boolean is
        (Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Model)));

      --  Flip a boolean setting in the open pane's draft and save it.
      procedure Save_Flipped (Setting : Files.Settings.Scalar_Setting) is
         Draft : Files.Settings.Settings_Draft := Files.Model.Settings_Pane.Draft_Of (Model);
      begin
         Draft.Scalars (Setting) :=
           To_Unbounded_String
             (if Files.Settings.Testing.Scalar_Text (Settings, Setting) = "true" then "false" else "true");
         Files.Overlays.Settings_Form.Set_Draft (Model, Draft);
         Files.Interaction.Testing.Execute_Command
           (Model, Settings, Path, Files.Commands.Save_Settings_Command, Result => Result);
      end Save_Flipped;

      --  Let the background read land, and say that it did.
      procedure Await_Read (What : String) is
         Landed : Boolean := False;
      begin
         for Attempt in Files_Suite.Support.Timing.Polling loop
            Landed := Files.Refresh.Advance (Model, Settings) or else Landed;
            exit when not Background_Read;
         end loop;
         Assert (Landed and then not Background_Read, What);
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
      Write_File (Join (Root, "Alpha.txt"));
      Write_File (Join (Root, ".hidden"));
      declare
         Load : constant Files.File_System.Directory_Load_Result :=
           Files_Suite.Listings.Load_Directory (Root, Settings);
      begin
         Files.Model.Initialize (Model, Root, Load.Items, Root);
      end;
      Files.Model.Jobs.Set_Background_Transfers (Model, True);
      Files.Model.Filtering.Set_Filter (Model, "a");
      Files.Model.Filtering.Note_Search_Results (Model, Files.UI_Types.Search_Names, "a");
      Select_Name (Model, "folder");
      Measure_Folder;
      Assert (Files.Model.Folder_Sizes.Cached_For (Model, Folder), "the selected folder's size is measured");
      Files.Overlays.Settings_Form.Begin_Edit (Model, Settings);

      --  A setting nothing listed depends on.
      Save_Flipped (Files.Settings.Show_File_Extensions_Setting);
      Assert (Ada.Directories.Exists (Path), "the save is written");
      Assert (Files.Model.Filtering.Search_Results_Are_Active (Model), "the search results stay shown");
      Assert (not Background_Read, "and nothing is read again");
      Assert (Files.Model.Folder_Sizes.Cached_For (Model, Folder), "the measured folder size stays");

      --  Hidden files shown: the results, made with them hidden, are
      --  searched again in the background, and stay shown.
      Save_Flipped (Files.Settings.Show_Hidden_Files_Setting);
      Assert (Settings.Show_Hidden_Files, "hidden files are shown now");
      Assert (Background_Read, "the results are searched again for them, in the background");
      Assert (Files.Model.Folder_Sizes.Cached_For (Model, Folder), "the folder size still stays");
      Await_Read ("the results' search again lands");
      Assert (Files.Model.Filtering.Search_Results_Are_Active (Model), "the results stay shown through it");

      --  Hidden again: the results take it in place.
      Save_Flipped (Files.Settings.Show_Hidden_Files_Setting);
      Assert (not Settings.Show_Hidden_Files, "hidden files are hidden again");
      Assert (Files.Model.Filtering.Search_Results_Are_Active (Model), "the results stay shown");
      Assert (not Background_Read, "taking it in place, with nothing read again");
      Save_Flipped (Files.Settings.Show_Hidden_Files_Setting);
      Assert (Background_Read, "shown once more, the results are searched again");
      Await_Read ("that search lands");

      --  A folder is read again for the hidden filter, its sizes kept.
      Files.Model.Filtering.Clear_Filter (Model);
      Save_Flipped (Files.Settings.Show_Hidden_Files_Setting);
      Assert (not Settings.Show_Hidden_Files, "hidden files are hidden again");
      Assert (Background_Read, "the folder is read again for it, in the background");
      Assert (Files.Model.Folder_Sizes.Cached_For (Model, Folder), "and its measured sizes stay");
      Await_Read ("the folder's read lands");
      Assert (not Files.Model.Filtering.Search_Results_Are_Active (Model)
              and then Files.Model.Visible_Index_Of (Model, Folder) /= 0,
              "and lists the folder");
      Files.Model.Selection.Clear (Model);
      Reset_Root;
   end Test_Pane_Save_Keeps_The_View;
