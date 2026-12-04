with Files.Model.Jobs;
with Files.Controller.Testing;
with Files.Drop_Events;
with Files.Model.Command_Palette;
with Files.Model.Pasting;
with Files_Suite.Support.Guards;
with Files_Suite.Support.Disk;
with Files_Suite.Support.Models;
with Files.Operation_Results;
separate (Files_Suite.Drags)
   --  Files dropped from the desktop while an overlay owns the input are not
   --  lost: they stay queued while the overlay is open -- a second drop
   --  behind the first, not over it -- and are imported, each in turn, once
   --  the overlay closes, by the background paste the window runs.
   procedure Test_Drop_Waits_For_Overlay (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Ada.Strings.Unbounded;
      Settings    : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Source_Path : constant String := Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "dropped.txt");
      Second_Path : constant String := Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "second.txt");
      Destination : constant String := Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "drop-target");
      Model       : aliased Files.Model.Window_Model;
      Paste : Files_Suite.Support.Guards.Paste_Guard (Model'Access);
      Queue       : Files.Drop_Events.Drop_Event_Source;
      Paths       : Files.Types.String_Vectors.Vector;
      Second      : Files.Types.String_Vectors.Vector;
      Finished    : Files.Operation_Results.Operation_Result;
      pragma Unreferenced (Finished);
   begin
      Files_Suite.Support.Disk.Reset_Root;
      Ada.Directories.Create_Path (Destination);
      Files_Suite.Support.Disk.Write_File (Source_Path, "dropped bytes");
      Files_Suite.Support.Disk.Write_File (Second_Path, "second bytes");
      Files.Model.Initialize (Model, Destination, Files.Items.Item_Vectors.Empty_Vector, Files_Suite.Support.Disk.Root);
      Files.Model.Jobs.Set_Background_Transfers (Model, True);
      Paths.Append (To_Unbounded_String (Source_Path));
      Files.Drop_Events.Queue (Queue, Paths);

      Files.Model.Command_Palette.Open (Model);
      --  A second drop while the first waits goes behind it.
      Second.Append (To_Unbounded_String (Second_Path));
      Files.Drop_Events.Queue (Queue, Second);
      Assert (not Files.Controller.Testing.Accepts_Drop_Import (Model), "an open palette does not accept a drop now");
      Files.Controller.Import_Pending_Drops (Model, Settings, Queue);
      Assert (Files.Drop_Events.Has_Pending (Queue), "the drop stays queued while the palette is open");
      Assert (not Files.Model.Jobs.Foreground_Job_Is_Active (Model)
              and then not Files.Model.Pasting.Conflict_Is_Active (Model),
              "nothing is imported behind the palette");

      Files.Model.Command_Palette.Close (Model);
      Assert (Files.Controller.Testing.Accepts_Drop_Import (Model),
              "with the palette closed the window accepts a drop");
      Files.Controller.Import_Pending_Drops (Model, Settings, Queue);
      Assert (Files.Model.Jobs.Foreground_Job_Is_Active (Model), "the first drop is imported by a paste");
      Assert (Files.Drop_Events.Has_Pending (Queue), "the second drop waits behind the first one's paste");
      Finished := Files_Suite.Support.Models.Finish_Paste (Model, Settings);
      Files.Controller.Import_Pending_Drops (Model, Settings, Queue);
      Assert (not Files.Drop_Events.Has_Pending (Queue), "the second drop is taken once the first paste ends");
      Finished := Files_Suite.Support.Models.Finish_Paste (Model, Settings);
      Assert (not Files.Model.Jobs.Foreground_Job_Is_Active (Model), "both imports end");
      Assert (Ada.Directories.Exists (Files_Suite.Support.Disk.Join (Destination, "dropped.txt")),
              "the first drop is imported");
      Assert (Ada.Directories.Exists (Files_Suite.Support.Disk.Join (Destination, "second.txt")),
              "the second drop is imported, not lost");
      Assert (Ada.Directories.Exists (Source_Path) and then Ada.Directories.Exists (Second_Path),
              "a drop copies: the sources stay");
      Files_Suite.Support.Guards.Release (Paste);
      Files_Suite.Support.Disk.Reset_Root;
   end Test_Drop_Waits_For_Overlay;
