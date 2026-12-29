with Files.Quick_Look.Preparation;
with Files_Suite.Listings;
with Files.Application.Window_Polls;
with Files.Images;
with Files.Application.Preview_Decoder;
with Files.Quick_Look;
with Files.Model.Quick_Look;
with Files_Suite.Support.Images;
with Files_Suite.Support.Timing;
with Files_Suite.Support.Models;
separate (Files_Suite.Thumbnails)
   procedure Test_Quick_Look_Decodes_Off_Thread (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Quick_Look.Content_Kind;
      use type Files.Model.Quick_Look.Image_Wanted;
      First  : constant String := Join (Root, "first.jpg");
      Second : constant String := Join (Root, "second.jpg");
      Bytes  : constant String := Files_Suite.Support.Images.Red_Jpeg_8x8;
      Image  : Files.Images.Decoded_Image;
      Ready  : Boolean := False;
      Model  : Files.Model.Window_Model;
   begin
      Reset_Root;
      Write_Binary_File (First, Bytes);
      Write_Binary_File (Second, Bytes);

      declare
         A : constant Files.Application.Window_Key := 101;
         B : constant Files.Application.Window_Key := 102;
         Asked : Boolean;

         procedure Await (Owner : Files.Application.Window_Key; Path : String) is
         begin
            Ready := False;
            for Attempt in Files_Suite.Support.Timing.Polling loop
               Files.Application.Preview_Decoder.Take (Owner, Path, "s1", 8, Image, Ready, Asked);
               exit when Ready;
            end loop;
         end Await;
      begin
         Files.Application.Preview_Decoder.Take (A, First, "s1", 8, Image, Ready, Asked);
         Assert (not Ready and then not Asked, "nothing is asked for before a request");
         Files.Application.Preview_Decoder.Request (A, First, "s1", 8);
         Await (A, First);
         Assert (Ready and then Image.Available, "the worker decodes a requested image");
         Assert (Image.Width in 1 .. 8 and then Image.Height in 1 .. 8, "to the size asked for");
         Files.Application.Preview_Decoder.Take (A, First, "s1", 8, Image, Ready, Asked);
         Assert (not Ready and then not Asked, "and hands it out once");

         --  Two windows at once: neither cancels the other.
         Files.Application.Preview_Decoder.Request (A, First, "s1", 8);
         Files.Application.Preview_Decoder.Request (B, Second, "s1", 8);
         Await (A, First);
         Assert (Ready, "the first window still gets its image when a second one asks");
         Await (B, Second);
         Assert (Ready, "and so does the second");

         --  One window moving on before its first is done: that result is
         --  never handed out.
         Files.Application.Preview_Decoder.Request (A, First, "s1", 8);
         Files.Application.Preview_Decoder.Request (A, Second, "s1", 8);
         Files.Application.Preview_Decoder.Take (A, First, "s1", 8, Image, Ready, Asked);
         Assert (not Ready and then not Asked, "the one left behind is no longer asked for");
         for Attempt in Files_Suite.Support.Timing.Polling loop
            Files.Application.Preview_Decoder.Take (A, First, "s1", 8, Image, Ready, Asked);
            Assert (not Ready, "the one left behind is never handed out");
            Files.Application.Preview_Decoder.Take (A, Second, "s1", 8, Image, Ready, Asked);
            exit when Ready;
         end loop;
         Assert (Ready, "the file now previewed is decoded");

         --  Two windows previewing the same file each get it.
         Files.Application.Preview_Decoder.Request (A, First, "s1", 8);
         Files.Application.Preview_Decoder.Request (B, First, "s1", 8);
         Await (A, First);
         Assert (Ready and then Image.Available, "one window gets a file another also asks for");
         Await (B, First);
         Assert (Ready and then Image.Available, "and so does the other");

         --  A file that does not decode is reported, and stays reported: the
         --  window does not ask for it again on every poll.
         Write_Binary_File (Join (Root, "broken.jpg"), "not a picture");
         Files.Application.Preview_Decoder.Request (A, Join (Root, "broken.jpg"), "s1", 8);
         Await (A, Join (Root, "broken.jpg"));
         Assert (Ready and then not Image.Available, "an undecodable file is reported as such");
         Files.Application.Preview_Decoder.Take (A, Join (Root, "broken.jpg"), "s1", 8, Image, Ready, Asked);
         Assert (Asked and then Ready and then not Image.Available,
                 "the failure is still there on the next poll, so nothing asks again");

         --  But only for that revision: once the file is written out and
         --  listed with a new stamp, the failure is not this file's, and the
         --  window asks again and gets the image.
         Write_Binary_File (Join (Root, "broken.jpg"), Bytes);
         Files.Application.Preview_Decoder.Take (A, Join (Root, "broken.jpg"), "s2", 8, Image, Ready, Asked);
         Assert (not Asked and then not Ready, "a failure of an older revision is not the new one's");
         Files.Application.Preview_Decoder.Request (A, Join (Root, "broken.jpg"), "s2", 8);
         Ready := False;
         for Attempt in Files_Suite.Support.Timing.Polling loop
            Files.Application.Preview_Decoder.Take (A, Join (Root, "broken.jpg"), "s2", 8, Image, Ready, Asked);
            exit when Ready;
         end loop;
         Assert (Ready and then Image.Available, "the new revision is decoded");

         --  A decode of an older revision still in work when the window asks
         --  for the new one is never handed out for it.
         Files.Application.Preview_Decoder.Request (A, First, "old", 8);
         Files.Application.Preview_Decoder.Request (A, First, "new", 8);
         Files.Application.Preview_Decoder.Take (A, First, "old", 8, Image, Ready, Asked);
         Assert (not Asked, "the older revision is no longer asked for");
         Ready := False;
         for Attempt in Files_Suite.Support.Timing.Polling loop
            Files.Application.Preview_Decoder.Take (A, First, "old", 8, Image, Ready, Asked);
            Assert (not Ready, "the older revision's decode is never handed out");
            Files.Application.Preview_Decoder.Take (A, First, "new", 8, Image, Ready, Asked);
            exit when Ready;
         end loop;
         Assert (Ready and then Image.Available, "the revision now listed is decoded");

         --  However many windows ask, none gives way to another: each gets
         --  its preview, and a window let go of drops its slot.
         for Owner in Files.Application.Window_Key range 201 .. 209 loop
            Files.Application.Preview_Decoder.Request (Owner, First, "s1", 8);
         end loop;
         for Owner in Files.Application.Window_Key range 201 .. 209 loop
            Await (Owner, First);
            Assert (Ready and then Image.Available, "window" & Owner'Image & " of nine gets its preview");
         end loop;
         Files.Application.Preview_Decoder.Release (201);
         Files.Application.Preview_Decoder.Take (201, First, "s1", 8, Image, Ready, Asked);
         Assert (not Asked, "a released window's slot is gone");
      end;

      --  Through the model: the preview opens at once, without its image,
      --  and Poll_Quick_Look asks for it and completes it.
      declare
         Load : constant Files.File_System.Directory_Load_Result :=
           Files_Suite.Listings.Load_Directory (Root, Files.Settings.Default_Settings);
      begin
         Files.Model.Initialize (Model, Root, Load.Items, Root);
      end;
      Files_Suite.Support.Models.Select_Name (Model, "first.jpg");
      Files.Model.Quick_Look.Open
        (Model, Files.Quick_Look.Preparation.Prepare (Files.Model.Selection.Selected_Item (Model)));
      Assert
        (Files.Model.Quick_Look.Content_Of (Model).Kind = Files.Quick_Look.Image_Content,
         "the preview opens as an image");
      Assert
        (Guikit.Shared_Bytes.Is_Empty (Files.Model.Quick_Look.Content_Of (Model).Image_Pixels),
         "without its decoded image: the decode is not done on the UI thread");
      for Attempt in Files_Suite.Support.Timing.Polling loop
         Files.Application.Window_Polls.Poll_Quick_Look (Model, 103);
         exit when not Guikit.Shared_Bytes.Is_Empty (Files.Model.Quick_Look.Content_Of (Model).Image_Pixels);
      end loop;
      Assert
        (not Guikit.Shared_Bytes.Is_Empty (Files.Model.Quick_Look.Content_Of (Model).Image_Pixels),
         "and gets its decoded image from the worker");

      --  Full size asks the worker for the image unscaled, one longer than
      --  any scaled decode is made (Max_Decoded_Side) included.
      declare
         Wide : constant Positive := Files.Images.Max_Decoded_Side + 52;
         Name : constant String := "wide.ppm";
         Head : constant String := "P6" & ASCII.LF & "2100 2" & ASCII.LF & "255" & ASCII.LF;
      begin
         Files_Suite.Support.Assert_Equal (Wide, 2100, "the image the test writes is as wide as it says");
         Write_Binary_File (Join (Root, Name), Head & String'(1 .. Wide * 2 * 3 => 'x'));
         declare
            Load : constant Files.File_System.Directory_Load_Result :=
              Files_Suite.Listings.Load_Directory (Root, Files.Settings.Default_Settings);
         begin
            Files.Model.Initialize (Model, Root, Load.Items, Root);
         end;
         Files_Suite.Support.Models.Select_Name (Model, Name);
         Files.Model.Quick_Look.Open
           (Model, Files.Quick_Look.Preparation.Prepare (Files.Model.Selection.Selected_Item (Model)));
         Files.Model.Quick_Look.Toggle_Full_Size (Model);
         Files.Model.Quick_Look.Set_Box (Model, 600, 400);
         for Attempt in Files_Suite.Support.Timing.Polling loop
            Files.Application.Window_Polls.Poll_Quick_Look (Model, 105);
            exit when Files.Model.Quick_Look.Full_Width (Model) > 0;
         end loop;
         Files_Suite.Support.Assert_Equal
           (Files.Model.Quick_Look.Full_Width (Model), Wide, "the full-size image has its own width");
         Files_Suite.Support.Assert_Equal
           (Files.Model.Quick_Look.View_Width (Model), 600, "and is shown cut to the panel");

         --  Fitted and zoomed, it is decoded as sharp as it is shown, the
         --  image itself once no scaled decode is; the size shown is the
         --  zoom's at once, whatever is here.
         Files.Model.Quick_Look.Close (Model);
         Files.Model.Quick_Look.Toggle_Full_Size (Model);
         Files.Model.Quick_Look.Open
           (Model, Files.Quick_Look.Preparation.Prepare (Files.Model.Selection.Selected_Item (Model)));
         declare
            --  Poll as the window does, until nothing is owed.
            procedure Settle is
            begin
               for Attempt in Files_Suite.Support.Timing.Polling loop
                  Files.Application.Window_Polls.Poll_Quick_Look (Model, 106);
                  exit when not Guikit.Shared_Bytes.Is_Empty (Files.Model.Quick_Look.Content_Of (Model).Image_Pixels)
                    and then not Files.Model.Quick_Look.Wanted_Image (Model).Wanted;
               end loop;
               Assert (not Files.Model.Quick_Look.Wanted_Image (Model).Wanted, "the decoder answers");
            end Settle;
         begin
            Settle;
            Files_Suite.Support.Assert_Equal
              (Files.Model.Quick_Look.Content_Of (Model).Image_Width, 1_024, "sharp for a box 600 across");
            Files.Model.Quick_Look.Zoom_To (Model, 300);
            Files_Suite.Support.Assert_Equal
              (Files.Model.Quick_Look.Full_Width (Model), 1_800, "three times the box at once");
            Files_Suite.Support.Assert_Equal
              (Files.Model.Quick_Look.View_Width (Model), 600, "of which the box holds its width");
            Settle;
            Files_Suite.Support.Assert_Equal
              (Files.Model.Quick_Look.Content_Of (Model).Image_Width, 2_048, "decoded larger for that");
            Files.Model.Quick_Look.Zoom_To (Model, 400);
            Assert (Files.Model.Quick_Look.Wanted_Image (Model) = (Wanted => True, Side => Files.Images.Own_Size),
                    "past the largest scaled decode the image itself is asked for");
            Settle;
            Files_Suite.Support.Assert_Equal
              (Files.Model.Quick_Look.Full_Width (Model), 2_400, "and shown as large as the zoom says");
         end;
      end;

      --  Previewing a file that does not decode yet (still being written),
      --  then listing it rewritten: Quick Look, prepared again for the new
      --  revision, asks again and shows the image, rather than keep the
      --  first failure for the path.
      Write_Binary_File (Join (Root, "late.jpg"), "not yet a picture");
      declare
         Load : constant Files.File_System.Directory_Load_Result :=
           Files_Suite.Listings.Load_Directory (Root, Files.Settings.Default_Settings);
      begin
         Files.Model.Initialize (Model, Root, Load.Items, Root);
      end;
      Files_Suite.Support.Models.Select_Name (Model, "late.jpg");
      Files.Model.Quick_Look.Open
        (Model, Files.Quick_Look.Preparation.Prepare (Files.Model.Selection.Selected_Item (Model)));
      declare
         Failed     : Boolean := False;
         Asked_Late : Boolean;
      begin
         for Attempt in Files_Suite.Support.Timing.Polling loop
            Files.Application.Window_Polls.Poll_Quick_Look (Model, 104);
            Files.Application.Preview_Decoder.Take
              (104, Join (Root, "late.jpg"), To_String (Files.Model.Quick_Look.Content_Of (Model).Source_Stamp),
               Files.Quick_Look.Preview_Side, Image, Failed, Asked_Late);
            exit when Failed;
         end loop;
         Assert (Failed and then not Image.Available, "the half-written file fails to decode");
      end;
      Write_Binary_File (Join (Root, "late.jpg"), Bytes & (1 .. 64 => ' '));
      declare
         Load : constant Files.File_System.Directory_Load_Result :=
           Files_Suite.Listings.Load_Directory (Root, Files.Settings.Default_Settings);
      begin
         Files.Model.Initialize (Model, Root, Load.Items, Root);
      end;
      Files_Suite.Support.Models.Select_Name (Model, "late.jpg");
      Files.Model.Quick_Look.Open
        (Model, Files.Quick_Look.Preparation.Prepare (Files.Model.Selection.Selected_Item (Model)));
      for Attempt in Files_Suite.Support.Timing.Polling loop
         Files.Application.Window_Polls.Poll_Quick_Look (Model, 104);
         exit when not Guikit.Shared_Bytes.Is_Empty (Files.Model.Quick_Look.Content_Of (Model).Image_Pixels);
      end loop;
      Assert
        (not Guikit.Shared_Bytes.Is_Empty (Files.Model.Quick_Look.Content_Of (Model).Image_Pixels),
         "the rewritten file's image is shown: the old revision's failure does not stand for it");
   end Test_Quick_Look_Decodes_Off_Thread;
