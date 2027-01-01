with Files.Commands.Status;
with Files.Folder_Size;
with Files.Model.Listing_Totals;
with Files.Operations.Navigation;
with Files.Preference_Types;
with Files.Rendering.Testing;
with Files_Suite.Support.Models;
separate (Files_Suite.Info)
   --  Show What Takes Up Space measures every folder, puts the largest first
   --  and says each row's share; it stays on in the folders opened from there
   --  and gives the window's own sort back when it is turned off.
   procedure Test_Space_Overview (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Types.Sort_Field;
      package Totals renames Files.Model.Listing_Totals;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model    : Files.Model.Window_Model;

      --  Hand over Bytes as the full size of the folder Name.
      procedure Measured (Name : String; Bytes : Long_Long_Integer) is
         Done : Files.Folder_Size.Measurement_Vectors.Vector;
      begin
         Done.Append
           (Files.Folder_Size.Measurement'
              (Path   => To_Unbounded_String (Join (Root, Name)),
               Result => (Available => True, Total_Bytes => Bytes, others => <>),
               Listed => Files.Types.Unknown_Time));
         Totals.Note (Model, Done);
      end Measured;

      function Name_At (Index : Positive) return String is (To_String (Files.Model.Visible_Item (Model, Index).Name));
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Join (Root, "a small"));
      Ada.Directories.Create_Path (Join (Root, "z large/inside"));
      Write_Binary_File (Join (Root, "file.bin"), [1 .. 200 => 'x']);
      Files_Suite.Support.Models.Open_Folder (Model, Root, Settings);
      Files.Model.Set_View_Mode (Model, Files.Preference_Types.Details);
      Files_Suite.Support.Assert_Equal (Name_At (1), "a small", "the folder is sorted by name");
      Assert (Files.Commands.Status.Is_Enabled (Files.Commands.Toggle_Space_Overview_Command, Model),
              "what takes up the space can be shown");

      Files_Suite.Support.Models.Run_Command (Files.Commands.Toggle_Space_Overview_Command, Model);
      Assert (Totals.Space_Is_Shown (Model), "it is shown");
      Totals.Retarget (Model, Wanted => True);
      Measured ("a small", 100);
      Measured ("z large", 700);
      Files_Suite.Support.Assert_Equal (Name_At (1), "z large", "the largest stands first");
      Files_Suite.Support.Assert_Equal (Name_At (3), "a small", "the smallest last");
      declare
         Snapshot : constant Files.Rendering.View_Snapshot := Files.Rendering.Testing.Build_Snapshot (Model);
      begin
         Assert (Snapshot.Space_Shown and then Snapshot.Show_Item_Totals, "the rows say so");
         Files_Suite.Support.Assert_Equal (Snapshot.Listing_Total_Bytes, 1_000, "the whole is all that is listed");
         Files_Suite.Support.Assert_Equal (Snapshot.Items (1).Total_Bytes, 700, "of which the first is the most");
      end;

      Files_Suite.Support.Discard
        (Files.Operations.Navigation.Select_Root (Model, Settings, Join (Root, "z large")));
      Assert (Totals.Space_Is_Shown (Model), "it stays shown in a folder opened from there");
      Assert (Files.Model.Sort_Field_Of (Model) = Files.Types.Sort_Size
              and then not Files.Model.Sort_Is_Ascending (Model),
              "the largest first there too");
      Files_Suite.Support.Models.Run_Command (Files.Commands.Toggle_Space_Overview_Command, Model);
      Assert (not Totals.Space_Is_Shown (Model), "it is turned off again");
      Assert (Files.Model.Sort_Field_Of (Model) = Files.Types.Sort_Name and then Files.Model.Sort_Is_Ascending (Model),
              "and the window's own sort comes back");
      Assert (not Files.Rendering.Testing.Build_Snapshot (Model).Space_Shown, "the rows show no share");
   end Test_Space_Overview;
