with Files.Commands.Status;
with Files.Images;
with Files_Suite.Support.Models;
separate (Files_Suite.Operations)
   --  The selected pictures are turned in their place and stay selected, a
   --  text among them is passed over, and one Undo turns them all back.
   procedure Test_Rotate_Pictures (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Dir      : constant String := Join (Root, "pictures");
      Model    : Files.Model.Window_Model;

      --  Name's size as "width x height".
      function Extent (Name : String) return String is
         Width, Height : Natural;
      begin
         Files.Images.File_Extent (Join (Dir, Name), Width, Height);
         return Width'Image & " x" & Height'Image;
      end Extent;

      --  Run what Started and wait for the view.
      function Ended
        (Started : Files.Operation_Results.Operation_Result) return Files.Operation_Results.Operation_Result
      is
         Done : constant Files.Operation_Results.Operation_Result := Complete_Operation (Model, Settings, Started);
      begin
         Await_View (Model, Settings);
         return Done;
      end Ended;

      function Rotate (Clockwise : Boolean) return Files.Operation_Results.Operation_Result is
        (Ended (Files_Suite.Operation_Commands.Rotate_Selected (Model, Settings, Clockwise)));
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Dir);
      Ada.Directories.Copy_File ("testfiles/png/rgb.png", Join (Dir, "a.png"));
      Ada.Directories.Copy_File ("testfiles/png/rgb.png", Join (Dir, "b.png"));
      Write_Binary_File (Join (Dir, "c.txt"), "text");
      Files_Suite.Support.Models.Open_Folder (Model, Dir, Settings);
      declare
         Upright : constant String := Extent ("a.png");
      begin
         Files.Model.Selection.Select_All_Visible (Model);
         Assert (Files.Commands.Status.Is_Enabled (Files.Commands.Rotate_Right_Command, Model),
                 "pictures among others can be turned");
         Assert (Rotate (Clockwise => True).Status = Files.Operation_Results.Operation_Success, "both are turned");
         Assert (Extent ("a.png") /= Upright and then Extent ("b.png") = Extent ("a.png"), "their sides are swapped");
         Assert (Files.Model.Selection.Selected_Count (Model) = 3, "what was selected stays so");

         Assert
           (Ended (Files_Suite.Operation_Commands.Undo_Last (Model, Settings)).Status
            = Files.Operation_Results.Operation_Success,
            "the turn is undone");
         Files_Suite.Support.Assert_Equal (Extent ("a.png"), Upright, "the first is turned back");
         Files_Suite.Support.Assert_Equal (Extent ("b.png"), Upright, "and the second");
         Assert
           (Ended (Files_Suite.Operation_Commands.Redo_Last (Model, Settings)).Status
            = Files.Operation_Results.Operation_Success,
            "and turned again by a redo");
         Assert (Extent ("b.png") /= Upright, "both once more");
      end;

      Files_Suite.Support.Models.Select_Name (Model, "c.txt");
      Assert (not Files.Commands.Status.Is_Enabled (Files.Commands.Rotate_Left_Command, Model),
              "a text cannot be turned");
   end Test_Rotate_Pictures;
