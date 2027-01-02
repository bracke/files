with Ada.Environment_Variables;
with Ada.Real_Time;
with Files.Application.Window_Polls;
with Files.Model.Jobs;
with Files.Model.Pasting;
with Files.Operation_Results;
with Files.Operations.Paste;
with Files.Rendering.Testing;
with Files_Suite.Support.Guards;
with Files_Suite.Support.Models;
with Files_Suite.Support.Timing;
separate (Files_Suite.Transfer)
   --  A paste under way says how many of its bytes are copied, of how many,
   --  and how fast they go: counted by its helper, which is held after its
   --  first block here.
   procedure Test_Copy_Progress (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Ada.Real_Time.Time;

      Key         : constant Files.Application.Window_Key := 157;
      Settings    : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Source      : constant String := Join (Root, "progress-source");
      Dest_Dir    : constant String := Join (Root, "progress-dest");
      Reached     : constant String := Join (Root, "progress-held");
      --  A file, and a folder with another in it.
      File_Bytes  : constant := 1_000_000;
      Inner_Bytes : constant := 500_000;
      Model       : aliased Files.Model.Window_Model;
      Paste       : Files_Suite.Support.Guards.Paste_Guard (Model'Access);
      pragma Unreferenced (Paste);
      Environment : Files_Suite.Support.Guards.Environment_Guard;
      Step        : Files.Operation_Results.Operation_Result;
      Paths       : Files.Types.String_Vectors.Vector;

      function Progress return Files.Model.Jobs.Foreground_Progress is
        (Files.Model.Jobs.Foreground_Progress_Of (Model));
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Dest_Dir);
      Ada.Directories.Create_Path (Join (Root, "progress-folder"));
      Write_Binary_File (Source, [1 .. File_Bytes => 'w']);
      Write_Binary_File (Join (Join (Root, "progress-folder"), "inner"), [1 .. Inner_Bytes => 'i']);
      Paths.Append (To_Unbounded_String (Source));
      Paths.Append (To_Unbounded_String (Join (Root, "progress-folder")));
      Files_Suite.Support.Models.Open_Folder (Model, Dest_Dir, Settings);

      Files_Suite.Support.Guards.Save (Environment, "FILES_TEST_COPY_PAUSE");
      Ada.Environment_Variables.Set ("FILES_TEST_COPY_PAUSE", Reached);
      Step := Files.Operations.Paste.Begin_Paste_To (Model, Settings, Paths, Dest_Dir);
      Assert (Files.Operation_Results."=" (Step.Status, Files.Operation_Results.Operation_Success), "the paste begins");
      for Attempt in Files_Suite.Support.Timing.Polling loop
         Step := Files.Job_Drivers.Foreground.Advance (Model, Settings, 1);
         Files.Application.Window_Polls.Poll_Copy_Size (Model, Key);
         exit when Progress.Copied > 0 and then Progress.Bytes_Total > 0;
      end loop;
      Ada.Environment_Variables.Clear ("FILES_TEST_COPY_PAUSE");
      Assert (Progress.Copied in 1 .. File_Bytes, "what its helper has copied so far:" & Progress.Copied'Image);
      Assert (Progress.Bytes_Total = File_Bytes + Inner_Bytes,
              "the file and what is in the folder:" & Progress.Bytes_Total'Image);

      --  The speed, over times of the test's own; what it waits is none of it.
      declare
         Base : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds (10);

         procedure Note (Bytes : Long_Long_Integer; At_Second : Natural) is
         begin
            Files.Model.Pasting.Note_Copied (Model, Bytes, Base + Ada.Real_Time.Seconds (At_Second));
         end Note;
         Speed : Long_Long_Integer;
      begin
         Files.Model.Jobs.Set_Paused (Model, True);
         Note (200_000, 0);
         Files.Model.Jobs.Set_Paused (Model, False);
         for Second in 1 .. 20 loop
            Note (200_000 + Long_Long_Integer (Second) * 10_000, Second);
         end loop;
         Speed := Progress.Bytes_A_Second;
         Assert (Speed in 9_900 .. 10_100, "ten thousand bytes a second:" & Speed'Image);
         Files.Model.Jobs.Set_Paused (Model, True);
         Note (400_000, 60);
         Files.Model.Jobs.Set_Paused (Model, False);
         Note (410_000, 61);
         Assert (abs (Progress.Bytes_A_Second - 10_000) < 200, "a pause does not slow it down");
      end;

      declare
         Frame : constant Files.Rendering.Frame_Commands :=
           Files.Rendering.Build_Frame_Commands (Files.Rendering.Testing.Build_Snapshot (Model), 900, 700, 20);
         Shown : Boolean := False;
      begin
         for Text of Frame.Overlay_Text loop
            Shown := Shown or else Ada.Strings.Fixed.Index (To_String (Text.Text), "/s") > 0;
         end loop;
         Assert (Shown, "the panel says how fast it goes");
      end;

      Files.Job_Drivers.Foreground.Cancel (Model);
      Step := Files_Suite.Support.Models.Finish_Paste (Model, Settings);
      Assert (Progress.Copied = 0 and then Progress.Bytes_Total = 0, "and nothing of it is left after it");
   end Test_Copy_Progress;
