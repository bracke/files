with Files.Refresh;
with Files_Suite.Support.Models;
with Files.Operations.Opening;
with Files_Suite.Listings;
with Files.Model.Jobs;
with Files.Operation_Results;
with Files_Suite.Support.Guards;
separate (Files_Suite.Thumbnails)
   procedure Test_Navigation_Defers_Thumbnails (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Photos   : constant String := Join (Root, "photos");
      Model    : Files.Model.Window_Model;
      Load     : Files.File_System.Directory_Load_Result;
      Step     : Files.Operation_Results.Operation_Result;
      --  Restores what the test changes, on failure too.
      Environment : Files_Suite.Support.Guards.Environment_Guard;

      function Photo_Has_Thumbnail return Boolean is
         Photo : constant Natural := Files_Suite.Support.Models.Visible_Index_Of (Model, "photo.png");
      begin
         return Photo /= 0 and then Files.Model.Visible_Item (Model, Photo).Thumbnail_Available;
      end Photo_Has_Thumbnail;
   begin
      Files_Suite.Support.Guards.Save (Environment, "XDG_CACHE_HOME");
      Reset_Root;
      Ada.Environment_Variables.Set ("XDG_CACHE_HOME", Join (Root, "cache-home"));
      Ada.Directories.Create_Path (Photos);
      Write_Binary_File
        (Join (Photos, "photo.png"),
         Minimal_Png_RGB
           (2, 2,
            Byte (0) & Byte (255) & Byte (0) & Byte (0) & Byte (0) & Byte (255) & Byte (0) &
            Byte (0) & Byte (0) & Byte (0) & Byte (255) & Byte (255) & Byte (255) & Byte (255)));

      Load := Files_Suite.Listings.Load_Directory_Deferring_Thumbnails (Photos, Settings);
      Assert (Load.Success and then Files.File_System.Thumbnails_Missing (Load.Items),
              "a listing the UI waits on does not decode the new photo");

      Load := Files_Suite.Listings.Load_Directory (Root, Settings);
      Files.Model.Initialize (Model, Root, Load.Items, Root);
      Select_Name (Model, "photos");
      Step := Files.Operations.Opening.Open_Selected (Model, Settings);
      Files_Suite.Support.Assert_Equal
        (Step.Status, Files.Operation_Results.Operation_Navigated, "opening the folder navigates into it");
      Assert (Files.Model.Current_Path (Model) = Photos and then not Photo_Has_Thumbnail,
              "opening the folder shows it at once, before its thumbnail exists");
      Assert (Files.Model.Refresh_Is_Owed (Model) and then Files.Model.Owed_Refresh_Force (Model),
              "and owes the background listing that makes it");
      Files.Refresh.Resume_Owed (Model, Settings);
      Assert (Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Model)),
              "which the window's poll starts");
      Await_Scheduled_Read (Model, Settings, "navigation defers thumbnails");
      Assert (Photo_Has_Thumbnail, "the background listing brings the thumbnail");
   end Test_Navigation_Defers_Thumbnails;
