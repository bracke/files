with Files.Commands.Status;
with Files.Model.Info_Pane;
with Files_Suite.Listings;
with Files.Application.Window_Polls;
with Files.Controller;
with Files.File_System.Checksums;
with Files_Suite.Support.Timing;
separate (Files_Suite.Info)
   procedure Test_Checksum_In_The_Info_Pane (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Model.Checksum_State;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model    : Files.Model.Window_Model;
      Load     : Files.File_System.Directory_Load_Result;
      Text     : constant String := Join (Root, "abc.txt");
      --  SHA-256 ("abc"), as FIPS 180-2 gives it.
      Expected : constant String := "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad";
      State    : Files.Model.Checksum_State;
      Hex      : Ada.Strings.Unbounded.Unbounded_String;
      Listed   : Files.Items.Directory_Item;
      Result   : Files.Controller.Controller_Result;
   begin
      Reset_Root;
      Write_Binary_File (Text, "abc");
      Assert (Ada.Strings.Unbounded.To_String (Files.File_System.Checksums.SHA256_Of (Text).Hex) = Expected,
              "the checksum is the file's SHA-256");
      Assert (not Files.File_System.Checksums.SHA256_Of (Join (Root, "missing")).Read, "a missing file is not read");

      Load := Files_Suite.Listings.Load_Directory (Root, Settings);
      Files.Model.Initialize (Model, Root, Load.Items, Root);
      Assert (Files.Model.Selection.Select_By_Name (Model, "abc.txt"), "the file is listed");
      Assert (Files.Commands.Status.Is_Enabled (Files.Commands.Compute_Checksum_Command, Model),
              "one file selected offers its checksum");
      Result :=
        Files.Controller.Execute_Non_Settings_Command (Files.Commands.Compute_Checksum_Command, Model, Settings);
      pragma Unreferenced (Result);
      Assert (Files.Model.Info_Pane.Info_Pane_Is_Open (Model), "asking opens the info pane");
      Listed := Files.Model.Selection.Selected_Item (Model);
      Files.Model.Info_Pane.Checksum_For (Model, Listed, State, Hex);
      Assert (State = Files.Model.Checksum_Wanted, "the pane shows it is being read");

      for Attempt in Files_Suite.Support.Timing.Polling loop
         Files.Application.Window_Polls.Poll_Selected_Item_Extra (Model, Files.Application.Window_Key (402));
         Files.Model.Info_Pane.Checksum_For (Model, Listed, State, Hex);
         exit when State /= Files.Model.Checksum_Wanted;
      end loop;
      Assert (State = Files.Model.Checksum_Ready and then Ada.Strings.Unbounded.To_String (Hex) = Expected,
              "the window's poll brings the checksum in");
      Files.Model.Info_Pane.Checksum_For
        (Model, (Listed with delta Full_Path => To_Unbounded_String (Join (Root, "other"))), State, Hex);
      Assert (State = Files.Model.Checksum_None, "another item shows no checksum");
      Files.Model.Info_Pane.Checksum_For
        (Model, (Listed with delta Size => Listed.Size + 1), State, Hex);
      Assert (State = Files.Model.Checksum_None, "nor does the file once it has changed");
   end Test_Checksum_In_The_Info_Pane;
