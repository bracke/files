with Files.Commands.Status;
with Files.Controller.Testing;
with Files.Images;
with Files.Model.Command_Palette;
with Files.Overlays.Command_Palette;
with Files_Suite.Support.Models;
with Guikit.Input;
separate (Files_Suite.Operations)
   --  Copies of the selected pictures at another size and in another format,
   --  beside them and named for it; the pictures stay, and Undo removes the
   --  copies.
   procedure Test_Copy_Pictures (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Dir      : constant String := Join (Root, "pictures");
      Model    : Files.Model.Window_Model;
      Own      : Files.Images.Decoded_Image;

      function Read (Name : String) return Files.Images.Decoded_Image is
        (Files.Images.Decode_Image_To_Pixels (Join (Dir, Name), Files.Images.Own_Size));

      function Byte_At (Picture : Files.Images.Decoded_Image; Offset : Natural) return Integer is
        (Integer (Picture.Pixels.Element (Picture.Pixels.First_Index + Offset)));

      function Plain (Value : Natural) return String is (Value'Image (2 .. Value'Image'Last));

      procedure Finish (Started : Files.Operation_Results.Operation_Result; What : String) is
      begin
         Assert (Complete_Operation (Model, Settings, Started).Status = Files.Operation_Results.Operation_Success,
                 What);
         Await_View (Model, Settings);
         Files_Suite.Support.Assert_Equal (Files.Model.Last_Error_Key (Model), "", What & " with nothing to say");
      end Finish;

      procedure Resize (Size : String) is
      begin
         Select_Name (Model, "a.png");
         Assert (Files.Commands.Status.Is_Enabled (Files.Commands.Resize_Pictures_Command, Model), "it can be resized");
         Files_Suite.Support.Models.Run_Command (Files.Commands.Resize_Pictures_Command, Model);
         Files.Model.Command_Palette.Set_Query (Model, Size);
         Files.Overlays.Command_Palette.Ensure_Listed (Model);
         Finish
           (Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Return).Operation,
            "resized to " & Size);
      end Resize;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Dir);
      Ada.Directories.Copy_File ("testfiles/png/rgb.png", Join (Dir, "a.png"));
      Write_Binary_File (Join (Dir, "c.txt"), "text");
      Own := Read ("a.png");
      Files_Suite.Support.Models.Open_Folder (Model, Dir, Settings);

      Resize ("200%");
      declare
         Name : constant String := "a (" & Plain (2 * Own.Width) & "x" & Plain (2 * Own.Height) & ").png";
         Copy : constant Files.Images.Decoded_Image := Read (Name);
      begin
         Assert (Copy.Available and then Copy.Width = 2 * Own.Width and then Copy.Height = 2 * Own.Height,
                 "the copy is twice as large and says so: " & Name);
         Files_Suite.Support.Assert_Equal (Files.Model.Selection.Selected_Name (Model), Name, "and is selected");
         Finish (Files_Suite.Operation_Commands.Undo_Last (Model, Settings), "undone");
         Assert (not Ada.Directories.Exists (Join (Dir, Name)), "the copy is gone again");
      end;
      Assert (Ada.Directories.Exists (Join (Dir, "a.png")), "the picture stays");

      Files.Model.Selection.Select_All_Visible (Model);
      Finish
        (Files.Controller.Execute_Non_Settings_Command
           (Files.Commands.Convert_To_JPEG_Command, Model, Settings).Operation,
         "converted to JPEG");
      declare
         Copy : constant Files.Images.Decoded_Image := Read ("a.jpg");
         --  Near enough for a photo's format, at the picture's middle.
         Middle : constant Natural := 4 * (Own.Width * (Own.Height / 2) + Own.Width / 2);
      begin
         Assert (Copy.Available and then Copy.Width = Own.Width and then Copy.Height = Own.Height,
                 "as large as it was");
         for Channel in 0 .. 2 loop
            Assert
              (abs (Byte_At (Own, Middle + Channel)
                    - Byte_At (Copy, Middle + Channel)) < 40,
               "and looks the same");
         end loop;
      end;
      Select_Name (Model, "c.txt");
      Assert (not Files.Commands.Status.Is_Enabled (Files.Commands.Convert_To_PNG_Command, Model),
              "a text is no picture to convert");
   end Test_Copy_Pictures;
