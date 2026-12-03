with Ada.Directories;
with Files.Preference_Types;
with Files.Settings.Path_References.Testing;
with Files.Settings.Storage;
with Files.Settings.Testing;
with Files_Suite.Support.Disk;
with Files_Suite.Listings;
with Files.Jobs.Process;
with Files.Model.Jobs;
with Files.Refresh;
separate (Files_Suite.Interaction)
   --  The window size is stored through the one settings decision: the
   --  stored size writes nothing, a new one is written and loads again, and
   --  one the file cannot hold is refused with the settings as they were.
   --  A closing window's writes (its size, a held save) put in force what
   --  they take in from another process but follow none of it: no read
   --  starts -- while a window still open reads its folder again.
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
      Files.Controller.Remember_Window_Size (Model, Settings, Path, 800, 600);
      Assert (not Ada.Directories.Exists (Path), "the stored size writes nothing");

      Files.Controller.Remember_Window_Size (Model, Settings, Path, 810, 620);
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
         Files.Controller.Remember_Window_Size (Model, Full, "", 810, 620);
         Files_Suite.Support.Assert_Equal
           (Full.Window_Width, Files.Settings.Default_Settings.Window_Width, "a size the file cannot hold is refused");
         Files_Suite.Support.Assert_Equal
           (Files.Model.Last_Error_Key (Model), "error.settings.full", "the error line says why");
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
         Files.Controller.Remember_Window_Size (Shown, Live, Path, 820, 630);

         --  A window still open follows what it takes in: it reads again.
         Flip_Hidden_Outside;
         Files.Controller.Persist_Settings (Shown, Live, Path);
         Assert (Reading, "an open window reads its folder again for a hidden filter taken in");
         Files.Refresh.Cancel (Shown);

         Flip_Hidden_Outside;
         Files.Controller.Remember_Window_Size (Shown, Live, Path, 830, 640);
         Assert (Live.Show_Hidden_Files = Files.Settings.Storage.Load_File (Path).Settings.Show_Hidden_Files,
                 "the closing window's size write takes the other process's change in");
         Assert (not Reading, "and starts no read for it");

         Flip_Hidden_Outside;
         Files.Model.Defer_Held_Save (Shown);
         Files.Controller.Persist_Held_Settings (Shown, Live, Path, Closing => True);
         Assert (Live.Show_Hidden_Files = Files.Settings.Storage.Load_File (Path).Settings.Show_Hidden_Files,
                 "a closing window's held save takes the other process's change in");
         Assert (not Reading, "and starts no read for it either");
      exception
         when others =>
            Files.Refresh.Cancel (Shown);
            raise;
      end;
   end Test_Remember_Window_Size;
