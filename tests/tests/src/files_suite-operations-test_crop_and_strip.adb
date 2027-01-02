with Files.Commands.Status;
with Files.Controller.Testing;
with Files.Images;
with Files.Model.Command_Palette;
with Files.Overlays.Command_Palette;
with Files_Suite.Support.Models;
with Guikit.Input;
with Guikit.Shared_Bytes;
separate (Files_Suite.Operations)
   --  A part of a picture is copied beside it and named for its size, and a
   --  photo is copied without what it says about itself, pixel for pixel.
   procedure Test_Crop_And_Strip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Dir      : constant String := Join (Root, "cropped");
      Secret   : constant String := "taken at home";
      Model    : Files.Model.Window_Model;
      Own      : Files.Images.Decoded_Image;

      function Read (Name : String) return Files.Images.Decoded_Image is
        (Files.Images.Decode_Image_To_Pixels (Join (Dir, Name), Files.Images.Own_Size));

      function Bytes_Of (Name : String) return String is (Project_Tools.Files.Read_Raw_File (Join (Dir, Name)));

      function Plain (Value : Natural) return String is (Value'Image (2 .. Value'Image'Last));

      procedure Finish (Started : Files.Operation_Results.Operation_Result; What : String) is
      begin
         Assert (Complete_Operation (Model, Settings, Started).Status = Files.Operation_Results.Operation_Success,
                 What);
         Await_View (Model, Settings);
         Files_Suite.Support.Assert_Equal (Files.Model.Last_Error_Key (Model), "", What & " with nothing to say");
      end Finish;

      procedure Crop (Text : String) is
      begin
         Select_Name (Model, "a.png");
         Assert (Files.Commands.Status.Is_Enabled (Files.Commands.Crop_Pictures_Command, Model), "it can be cut");
         Files_Suite.Support.Models.Run_Command (Files.Commands.Crop_Pictures_Command, Model);
         Files.Model.Command_Palette.Set_Query (Model, Text);
         Files.Overlays.Command_Palette.Ensure_Listed (Model);
         Finish (Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Return).Operation,
                 "cut to " & Text);
      end Crop;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Dir);
      Ada.Directories.Copy_File ("testfiles/png/rgb.png", Join (Dir, "a.png"));
      declare
         Photo : constant String := Project_Tools.Files.Read_Raw_File ("testfiles/jpeg/baseline-420.jpg");
         --  A comment, right behind the start.
         Said  : constant String :=
           Character'Val (16#FF#) & Character'Val (16#FE#) & Character'Val (0) & Character'Val (Secret'Length + 2)
           & Secret;
      begin
         Write_Binary_File
           (Join (Dir, "b.jpg"),
            Photo (Photo'First .. Photo'First + 1) & Said & Photo (Photo'First + 2 .. Photo'Last));
      end;
      Own := Read ("a.png");
      Files_Suite.Support.Models.Open_Folder (Model, Dir, Settings);

      Crop ("3x2+1+2");
      declare
         Part : constant Files.Images.Decoded_Image := Read ("a (3x2).png");
      begin
         Assert (Part.Available and then Part.Width = 3 and then Part.Height = 2, "the part has the size typed");
         for Row in 0 .. 1 loop
            for Column in 0 .. 11 loop
               Assert
                 (Natural (Part.Pixels.Element (Part.Pixels.First_Index + Row * 12 + Column))
                  = Natural (Own.Pixels.Element (Own.Pixels.First_Index + ((Row + 2) * Own.Width + 1) * 4 + Column)),
                  "and starts where that was said");
            end loop;
         end loop;
      end;
      Finish (Files_Suite.Operation_Commands.Undo_Last (Model, Settings), "undone");
      Assert (not Ada.Directories.Exists (Join (Dir, "a (3x2).png")), "the copy is gone again");

      --  Enter on nothing typed takes the first shape offered: a square.
      Crop ("");
      declare
         Side : constant String := Plain (Natural'Min (Own.Width, Own.Height));
      begin
         Assert (Ada.Directories.Exists (Join (Dir, "a (" & Side & "x" & Side & ").png")), "the largest square");
      end;

      Select_Name (Model, "b.jpg");
      Finish
        (Files.Controller.Execute_Non_Settings_Command
           (Files.Commands.Remove_Picture_Details_Command, Model, Settings).Operation,
         "copied without its details");
      Assert (Ada.Strings.Fixed.Index (Bytes_Of ("b.jpg"), Secret) > 0, "the photo is as it was");
      Assert (Ada.Strings.Fixed.Index (Bytes_Of ("b (no details).jpg"), Secret) = 0, "the copy says nothing");
      Own := Read ("b.jpg");
      Assert (Own.Available and then Guikit.Shared_Bytes.Byte_Vectors."=" (Read ("b (no details).jpg").Pixels,
                                                          Own.Pixels),
              "and is the same picture");
   end Test_Crop_And_Strip;
