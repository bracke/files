with GNAT.OS_Lib;
with Ada.Strings.Fixed;
with Files.Application.Window_Polls;
with Files.Model.Media_Details;
with Files.Preference_Types;
with Files_Suite.Support.Models;
with Files_Suite.Support.Timing;
separate (Files_Suite.Info)
   --  The details view's columns for pictures and sounds: read from the files
   --  while one is shown, drawn in the rows, read anew for a file that
   --  changed, and forgotten once none is shown.
   procedure Test_Media_Columns (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      package Media renames Files.Model.Media_Details;
      Key      : constant Files.Application.Window_Key := 134;
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Hidden   : constant Files.Preference_Types.Detail_Column_Visibility := Settings.Column_Visible;
      Model    : Files.Model.Window_Model;

      function Four (Value : Natural) return String is
        ([Character'Val (Value mod 256), Character'Val (Value / 256 mod 256),
          Character'Val (Value / 65_536 mod 256), Character'Val (Value / 16_777_216)]);
      function Two (Value : Natural) return String is (Four (Value) (1 .. 2));

      --  65 seconds of silence, 100 samples of 8 bits a second, by Artist.
      function Sound (Artist : String) return String is
         Samples : constant := 6_500;
         Info    : constant String := "INFOIART" & Four (Artist'Length) & Artist;
      begin
         return
           "RIFF" & Four (36 + 8 + Info'Length + Samples) & "WAVEfmt " & Four (16) & Two (1) & Two (1) & Four (100)
           & Four (100) & Two (1) & Two (8) & "LIST" & Four (Info'Length) & Info
           & "data" & Four (Samples) & [1 .. Samples => Character'Val (128)];
      end Sound;

      procedure Read_All (Visible : Files.Preference_Types.Detail_Column_Visibility) is
      begin
         for Attempt in Files_Suite.Support.Timing.Polling loop
            Files.Application.Window_Polls.Poll_Media_Details (Model, Visible, Key);
            exit when Media.Batch (Model).Is_Empty;
         end loop;
         Assert (Media.Batch (Model).Is_Empty, "the files are read to the end");
      end Read_All;

      --  Whether the frame draws Text anywhere.
      function Is_Drawn (Text : String) return Boolean is
         Frame : constant Files.Rendering.Frame_Commands :=
           Files.Rendering.Build_Frame_Commands
             (Files.Rendering.Build_Snapshot (Model, Settings), 1_600, 600, 20);
      begin
         return (for some Command of Frame.Text =>
                   Ada.Strings.Fixed.Index (To_String (Command.Text), Text) > 0);
      end Is_Drawn;
   begin
      Reset_Root;
      Write_Binary_File (Join (Root, "picture.ppm"), "P6 3 2 255" & ASCII.LF & [1 .. 18 => 'x']);
      Write_Binary_File (Join (Root, "song.wav"), Sound ("Anna Author "));
      Write_Binary_File (Join (Root, "broken.mp3"), "no sound at all");
      Write_Binary_File (Join (Root, "words.txt"), "words");
      Files_Suite.Support.Models.Open_Folder (Model, Root, Settings);
      Files.Model.Set_View_Mode (Model, Files.Preference_Types.Details);

      Read_All (Hidden);
      Files_Suite.Support.Assert_Equal
        (Media.Facts_Of (Model, To_Unbounded_String (Join (Root, "picture.ppm"))).Width, 0,
         "nothing is read while no such column is shown");

      for Column in Files.Preference_Types.Media_Detail_Column loop
         Settings := Files.Settings.Toggle_Column (Settings, Column);
      end loop;
      Files.Application.Window_Polls.Poll_Media_Details (Model, Settings.Column_Visible, Key);
      Files_Suite.Support.Assert_Equal
        (Natural (Media.Batch (Model).Length), 3, "the picture and the sounds are asked for, not the text");
      Read_All (Settings.Column_Visible);
      Assert (Is_Drawn ("3 " & Character'Val (16#C3#) & Character'Val (16#97#) & " 2"), "the picture's size is drawn");
      Assert (Is_Drawn ("1:05"), "the sound's length is drawn");
      Assert (Is_Drawn ("Anna Author"), "its artist is drawn");

      --  The file changed: listed anew, it is read anew.
      Write_Binary_File (Join (Root, "picture.ppm"), "P6 2 4 255" & ASCII.LF & [1 .. 24 => 'x']);
      GNAT.OS_Lib.Set_File_Last_Modify_Time_Stamp
        (Join (Root, "picture.ppm"), GNAT.OS_Lib.GM_Time_Of (2031, 2, 3, 4, 5, 6));
      Files_Suite.Support.Models.Open_Folder (Model, Root, Settings);
      Files.Model.Set_View_Mode (Model, Files.Preference_Types.Details);
      Read_All (Settings.Column_Visible);
      Files_Suite.Support.Assert_Equal
        (Media.Facts_Of (Model, To_Unbounded_String (Join (Root, "picture.ppm"))).Height, 4,
         "the changed picture's size is read anew");

      Read_All (Hidden);
      Files_Suite.Support.Assert_Equal
        (Media.Facts_Of (Model, To_Unbounded_String (Join (Root, "picture.ppm"))).Width, 0,
         "what was read is forgotten once no such column is shown");
      Assert (not Is_Drawn ("Anna Author"), "and no longer drawn");
   end Test_Media_Columns;
