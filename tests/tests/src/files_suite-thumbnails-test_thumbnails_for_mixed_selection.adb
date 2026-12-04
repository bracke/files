with Files_Suite.Listings;
with Files.Model.Jobs;
with Files.Operation_Results;
with Files_Suite.Support.Guards;
separate (Files_Suite.Thumbnails)
   --  Generate Thumbnails over a selection mixing folders and images: a
   --  folder, which has no thumbnail, is passed over, and every image after
   --  it still gets its own -- in a window running its reads in the
   --  background, as the program's does. A selection with nothing to give a
   --  thumbnail fails, saying why.
   procedure Test_Thumbnails_For_Mixed_Selection (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings    : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Folder      : constant String := Join (Root, "mixed");
      Cache_Home  : constant String := Join (Root, "cache-home");
      Environment : Files_Suite.Support.Guards.Environment_Guard;
      Load        : Files.File_System.Directory_Load_Result;
      Model       : Files.Model.Window_Model;
      Routed      : Files.Controller.Controller_Result;
      Red         : constant String :=
        "P3" & ASCII.LF & "2 2" & ASCII.LF & "255" & ASCII.LF
        & "255 0 0 255 0 0" & ASCII.LF & "255 0 0 255 0 0" & ASCII.LF;

      procedure Show_All is
      begin
         Load := Files_Suite.Listings.Load_Directory (Folder, Settings);
         Files.Model.Initialize (Model, Folder, Load.Items, Root);
         Files.Model.Jobs.Set_Background_Transfers (Model, True);
         Files.Model.Selection.Select_All_Visible (Model);
      end Show_All;

      function Cache return String is
        (Files.File_System.Thumbnails.Default_Thumbnail_Cache_Directory (Folder));
   begin
      Reset_Root;
      Files_Suite.Support.Guards.Save (Environment, "XDG_CACHE_HOME");
      Ada.Environment_Variables.Set ("XDG_CACHE_HOME", Cache_Home);
      Ada.Directories.Create_Path (Join (Folder, "a-folder"));
      Ada.Directories.Create_Path (Join (Folder, "b-folder"));
      Write_File (Join (Folder, "c-first.ppm"), Red);
      Write_File (Join (Folder, "d-second.ppm"), Red);

      Show_All;
      Files_Suite.Support.Assert_Equal (Files.Model.Selection.Selected_Count (Model), 4, "all four are selected");
      Routed := Files.Controller.Execute_Non_Settings_Command
        (Files.Commands.Generate_Thumbnails_Command, Model, Settings);
      Files_Suite.Support.Assert_Equal
        (Routed.Operation.Status, Files.Operation_Results.Operation_Success,
         "folders among the images do not fail the command");
      Assert (Ada.Directories.Exists (Files.File_System.Thumbnails.Thumbnail_Path_For (Join (Folder, "c-first.ppm"),
                                                                                       Cache)),
              "the first image after the folders gets its thumbnail");
      Assert (Ada.Directories.Exists (Files.File_System.Thumbnails.Thumbnail_Path_For (Join (Folder, "d-second.ppm"),
                                                                                       Cache)),
              "and so does the image after it");
      Files_Suite.Operations_Support.Await_View (Model, Settings);

      --  Folders alone: nothing has a thumbnail to make.
      Ada.Directories.Delete_File (Join (Folder, "c-first.ppm"));
      Ada.Directories.Delete_File (Join (Folder, "d-second.ppm"));
      Show_All;
      Routed := Files.Controller.Execute_Non_Settings_Command
        (Files.Commands.Generate_Thumbnails_Command, Model, Settings);
      Files_Suite.Support.Assert_Equal
        (Routed.Operation.Status, Files.Operation_Results.Operation_Failed,
         "a selection of folders alone has no thumbnail to make");
      Assert (Length (Routed.Operation.Error_Key) > 0
              and then Files.Model.Last_Error_Key (Model) = To_String (Routed.Operation.Error_Key),
              "and says why: " & To_String (Routed.Operation.Error_Key));
   end Test_Thumbnails_For_Mixed_Selection;
