with Ada.Directories;
with Files.Preference_Types;
with Files.Settings.Path_References.Testing;
with Files.Settings.Storage;
with Files.Settings.Storage.Testing;
with Files.Settings.Testing;
with Files_Suite.Support.Disk;
with Files_Suite.Listings;
with Files.Jobs.Process;
with Files.Model.Jobs;
with Files.Refresh;
with Files.Refresh.Testing;
with Files.Application.Settings_Sharing;
with Files.Application.Windows.Testing;
with Files.Commands;
with Files.Operation_Results;
separate (Files_Suite.Interaction)
   --  A window's size is stored as it ends (Controller.End_Window), through
   --  the one settings decision: the stored size writes nothing, a new one
   --  is written and loads again, and one the file cannot hold is refused
   --  with the settings as they were. Ending writes once, what a held key
   --  deferred with the size, and puts in force what the write takes in from
   --  another process but follows none of it: no read starts -- while a
   --  window still open reads its folder again. A window about to close
   --  takes another window's settings without following them either, and a
   --  settings command whose write takes in another process's change reads
   --  the folder once.
   procedure Test_Remember_Window_Size (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Path     : constant String := Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "size.conf");
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model    : Files.Model.Window_Model;
   begin
      Files_Suite.Support.Disk.Reset_Root;
      Files.Model.Initialize (Model, "/", Files.Items.Item_Vectors.Empty_Vector, "/");
      Settings.Window_Width := 800;
      Settings.Window_Height := 600;
      Files.Controller.End_Window (Model, Settings, Path, 800, 600);
      Assert (not Ada.Directories.Exists (Path), "the stored size writes nothing");
      Files.Controller.End_Window (Model, Settings, Path, 0, 0);
      Assert (not Ada.Directories.Exists (Path), "nor does an unknown size");

      Files.Controller.End_Window (Model, Settings, Path, 810, 620);
      Assert (Ada.Directories.Exists (Path), "a new size is written");
      declare
         Loaded : constant Files.Settings.Settings_Parse_Result := Files.Settings.Storage.Load_File (Path);
      begin
         Assert (Loaded.Success, "the written file loads");
         Files_Suite.Support.Assert_Equal
           (Loaded.Settings.Window_Width, Settings.Window_Width, "the width loads again");
         Files_Suite.Support.Assert_Equal
           (Loaded.Settings.Window_Height, Settings.Window_Height, "the height loads again");
         Files_Suite.Support.Assert_Equal (Settings.Window_Width, 810, "the live settings hold the new width");
      end;

      --  Full: a default size is not written, so a new one costs entries.
      declare
         Full  : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
         Index : Natural := 3_500;
      begin
         for Item in 1 .. Index loop
            Files.Settings.Path_References.Testing.Set_Label (Full, "/d/f" & Item'Image, Files.Preference_Types.Gray);
         end loop;
         loop
            Index := Index + 1;
            Files.Settings.Path_References.Testing.Set_Label (Full, "/d/f" & Index'Image, Files.Preference_Types.Gray);
            exit when not Files.Settings.Testing.Loadable (Full);
         end loop;
         Files.Settings.Path_References.Testing.Set_Label
           (Full, "/d/f" & Index'Image, Files.Preference_Types.No_Label);
         Assert (Files.Settings.Testing.Loadable (Full), "the settings are full but load");
         Files.Controller.End_Window (Model, Full, "", 810, 620);
         Files_Suite.Support.Assert_Equal
           (Full.Window_Width, Files.Settings.Default_Settings.Window_Width, "a size the file cannot hold is refused");
         Files_Suite.Support.Assert_Equal
           (Files.Model.Last_Error_Key (Model), "error.settings.full", "the error line says why");

         --  A held step with the refused size: the held settings are still
         --  written, alone, once.
         declare
            Full_Path : constant String := Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "full.conf");
            Before    : constant Natural := Files.Settings.Storage.Testing.Files_Written;
         begin
            Files.Model.Defer_Held_Save (Model);
            Files.Controller.End_Window (Model, Full, Full_Path, 810, 620);
            Files_Suite.Support.Assert_Equal
              (Full.Window_Width, Files.Settings.Default_Settings.Window_Width, "the size is refused again");
            Files_Suite.Support.Assert_Equal
              (Files.Settings.Storage.Testing.Files_Written - Before, 1,
               "a held step with a refused size is written once, alone");
            Assert (Ada.Directories.Exists (Full_Path), "the held settings are in the file");
            Assert (not Files.Model.Held_Save_Is_Deferred (Model), "and the held save is taken");
         end;
      end;

      declare
         Folder  : constant String := Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "shown");
         Shown   : Files.Model.Window_Model;
         Live    : Files.Settings.Settings_Model := Files.Settings.Default_Settings;

         function Reading return Boolean is
           (Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Shown)));

         --  Another process shows hidden files or hides them again.
         procedure Flip_Hidden_Outside is
            Outside : Files.Settings.Settings_Model := Files.Settings.Storage.Load_File (Path).Settings;
         begin
            Outside.Show_Hidden_Files := not Live.Show_Hidden_Files;
            Files_Suite.Support.Disk.Write_File (Path, Files.Settings.To_Text (Outside));
         end Flip_Hidden_Outside;
      begin
         Ada.Directories.Create_Path (Folder);
         Files_Suite.Support.Disk.Write_File (Files_Suite.Support.Disk.Join (Folder, ".hidden"), "h");
         Files.Model.Initialize
           (Shown, Folder, Files_Suite.Listings.Load_Directory (Folder, Live).Items, Folder);
         Files.Model.Jobs.Set_Background_Transfers (Shown, True);
         Files.Controller.End_Window (Shown, Live, Path, 820, 630);

         --  A window still open follows what it takes in: it reads again.
         Flip_Hidden_Outside;
         Files.Controller.Persist_Settings (Shown, Live, Path);
         Assert (Reading, "an open window reads its folder again for a hidden filter taken in");
         Files.Refresh.Cancel (Shown);

         --  Ending with a new size: the write takes the change in, follows none of it.
         declare
            Flipped : constant Boolean := not Live.Show_Hidden_Files;
         begin
            Flip_Hidden_Outside;
            Files.Controller.End_Window (Shown, Live, Path, 830, 640);
            Assert (Live.Show_Hidden_Files = Flipped,
                    "the ending window's size write takes the other process's change in");
            Assert (Files.Settings.Storage.Load_File (Path).Settings.Show_Hidden_Files = Flipped
                    and then Files.Settings.Storage.Load_File (Path).Settings.Window_Width = 830,
                    "and writes it with the size");
            Assert (not Reading, "and starts no read for it");
         end;

         --  Ending with a held save and the stored size: the held save alone,
         --  the deferral taken.
         declare
            Flipped : constant Boolean := not Live.Show_Hidden_Files;
         begin
            Flip_Hidden_Outside;
            Files.Model.Defer_Held_Save (Shown);
            Files.Controller.End_Window (Shown, Live, Path, 830, 640);
            Assert (Live.Show_Hidden_Files = Flipped,
                    "an ending window's held save takes the other process's change in");
            Assert (not Reading, "and starts no read for it either");
            Assert (not Files.Model.Held_Save_Is_Deferred (Shown), "the held save is taken");
         end;

         --  Ending with a held save and a new size: one write holds both.
         declare
            Before : constant Natural := Files.Settings.Storage.Testing.Files_Written;
         begin
            Files.Model.Defer_Held_Save (Shown);
            Files.Controller.End_Window (Shown, Live, Path, 840, 650);
            Files_Suite.Support.Assert_Equal
              (Files.Settings.Storage.Testing.Files_Written - Before, 1, "a held step and a new size write once");
            Files_Suite.Support.Assert_Equal
              (Files.Settings.Storage.Load_File (Path).Settings.Window_Width, 840, "the one write holds the size");
            Assert (not Files.Model.Held_Save_Is_Deferred (Shown), "and takes the held save");
         end;

         --  A window about to close takes another window's settings, no more.
         declare
            Shared       : Files.Settings.Settings_Model := Live;
            Frame_Cached : Boolean;
         begin
            Shared.Show_Hidden_Files := not Live.Show_Hidden_Files;
            Files.Application.Settings_Sharing.Adopt_Window (Shown, Live, Shared, Frame_Cached, Closing => True);
            Assert (Live.Show_Hidden_Files = Shared.Show_Hidden_Files, "a closing window takes shared settings");
            Assert (not Reading, "and starts no read for them");
            Shared.Show_Hidden_Files := not Live.Show_Hidden_Files;
            Files.Application.Settings_Sharing.Adopt_Window (Shown, Live, Shared, Frame_Cached);
            Assert (Reading, "a window staying open reads its folder again for them");
            Files.Refresh.Cancel (Shown);
         end;

         --  Which window is about to close is the window layer's to say: a
         --  second window marked closing takes the first's change without a
         --  read, open it reads; as the application ends every window is
         --  marked first, so none after the first starts a read either.
         declare
            Changed : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
         begin
            Changed.Show_Hidden_Files := not Changed.Show_Hidden_Files;
            Files_Suite.Support.Assert_Equal
              (Files.Application.Windows.Testing.Reads_Started_Sharing (Shown, Changed, Second_Closing => False), 1,
               "a window left open reads for another's hidden-filter change");
            Files_Suite.Support.Assert_Equal
              (Files.Application.Windows.Testing.Reads_Started_Sharing (Shown, Changed, Second_Closing => True), 0,
               "a window marked closing takes it without a read");
            Files_Suite.Support.Assert_Equal
              (Files.Application.Windows.Testing.Reads_Started_Ending_All (Shown, Changed), 0,
               "ending the application starts no read in the windows still to close");
            --  The loop's release marks every window asked to close before
            --  releasing any: both close, the one released second only takes
            --  the first's change, and the window not asked to close stays
            --  open and reads for it.
            declare
               Reads, Left_Open : Natural;
            begin
               Files.Application.Windows.Testing.Close_Windows_Asked_To (Shown, Changed, Reads, Left_Open);
               Files_Suite.Support.Assert_Equal
                 (Left_Open, 1, "every window asked to close is released, and only those");
               Files_Suite.Support.Assert_Equal
                 (Reads, 1, "only the window left open reads for another's change; one asked to close takes it");
            end;
         end;

         --  A settings command (extensions shown) whose write takes in
         --  another process's hidden-filter change, over an error line an
         --  earlier write left: the line is cleared and the folder read once
         --  -- not read for the change taken in, made stale by the clear and
         --  read again.
         Files.Model.Set_Error (Shown, "error.settings.not_persisted");
         Flip_Hidden_Outside;
         declare
            Started : constant Natural := Files.Refresh.Testing.Reads_Started;
            Outcome : constant Files.Controller.Controller_Result :=
              Files.Controller.Complete_Settings_Command
                (Files.Controller.Execute_Non_Settings_Command
                   (Files.Commands.Toggle_Show_Extensions_Command, Shown, Live),
                 Shown, Live, Path);
         begin
            Assert (Files.Operation_Results."=" (Outcome.Operation.Status, Files.Operation_Results.Operation_Success),
                    "the command is saved");
            Files_Suite.Support.Assert_Equal
              (Files.Model.Last_Error_Key (Shown), "", "the earlier write's error cleared");
            Assert (Reading, "the folder is read for the hidden filter taken in");
            Files_Suite.Support.Assert_Equal
              (Files.Refresh.Testing.Reads_Started - Started, 1, "once");
         end;
         Files.Refresh.Cancel (Shown);
      exception
         when others =>
            Files.Refresh.Cancel (Shown);
            raise;
      end;
   end Test_Remember_Window_Size;
