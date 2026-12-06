with Files.Controller.Testing;
with Files.File_System.Permissions.Testing;
with Files.File_System_Types;
with Files.Model.Info_Pane;
with Files_Suite.Listings;
with Files_Suite.Support.Disk;
separate (Files_Suite.Info)
   procedure Test_Recursive_Folder_Size (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Tree     : constant String := Join (Root, "tree");
      Nested   : constant String := Join (Tree, "nested");
      Load     : Files.File_System.Directory_Load_Result;
      Model    : Files.Model.Window_Model;
      Size     : Files.File_System_Types.Directory_Size_Result;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Nested);
      Write_Binary_File (Join (Tree, "a.txt"), "12345");   --  5 bytes
      Write_Binary_File (Join (Tree, "b.txt"), "678");     --  3 bytes
      Write_Binary_File (Join (Nested, "c.txt"), "90");    --  2 bytes

      Size := Files.File_System.Directory_Size (Tree);
      Assert (Size.Available, "recursive size is available for a real directory");
      Files_Suite.Support.Assert_Equal (Size.Total_Bytes, 10, "recursive size sums all descendant file bytes");
      Files_Suite.Support.Assert_Equal (Size.File_Count, 3, "recursive size counts every descendant regular file");
      Assert (not Size.Capped, "a small tree does not trip the entry/depth cap");

      --  A symlink cycle must not hang or be followed. Measure with the loop
      --  present, then remove the link before any assertion so a failure cannot
      --  leave a self-referential tree that later cleanup cannot delete.
      if Files_Suite.Support.Disk.Create_Symlink (Tree, Join (Tree, "loop")) then
         declare
            Guarded : constant Files.File_System_Types.Directory_Size_Result :=
              Files.File_System.Directory_Size (Tree);
         begin
            --  A link to a directory is a directory entry on Windows, so
            --  Delete_File will not take it. Delete_Tree removes a link without
            --  following it, whichever kind of entry the platform made it.
            Project_Tools.Files.Delete_Tree (Join (Tree, "loop"));
            Assert (Guarded.Available, "size walk completes despite a symlink cycle");
            Files_Suite.Support.Assert_Equal (Guarded.Total_Bytes, 10, "symlinked directory is not descended into");
         end;
      else
         Files_Suite.Support.Disk.Link_Not_Made ("Test_Recursive_Folder_Size", Files_Suite.Support.Disk.Symbolic_Link);
      end if;

      declare
         Root_Link : constant String := Join (Root, "size-root-link");
      begin
         if Files_Suite.Support.Disk.Create_Symlink (Tree, Root_Link) then
            declare
               Guarded : constant Files.File_System_Types.Directory_Size_Result :=
                 Files.File_System.Directory_Size (Root_Link);
            begin
               Project_Tools.Files.Delete_Tree (Root_Link);
               Assert (not Guarded.Available, "folder sizing refuses a symlink supplied as its root: unavailable");
               Files_Suite.Support.Assert_Equal
                 (Guarded.Total_Bytes,
                  0,
                  "folder sizing refuses a symlink supplied as its root: no bytes");
               Files_Suite.Support.Assert_Equal
                 (Guarded.Item_Count,
                  0,
                  "folder sizing refuses a symlink supplied as its root: no items");
            end;
         else
            Files_Suite.Support.Disk.Link_Not_Made ("Test_Recursive_Folder_Size",
                                                    Files_Suite.Support.Disk.Symbolic_Link);
         end if;
      end;

      --  A root that cannot be enumerated is not an empty directory.  Gate the
      --  assertion on the host actually denying the search (for example, a
      --  privileged test process may still enumerate mode 000).
      declare
         Locked      : constant String := Join (Root, "locked-size-root");
         Search      : Ada.Directories.Search_Type;
         Dir_Item    : Ada.Directories.Directory_Entry_Type;
         Started     : Boolean := False;
         Denied      : Boolean := False;
         Mutation    : Files.File_System.Mutation_Result;
         Guarded     : Files.File_System_Types.Directory_Size_Result;
      begin
         Ada.Directories.Create_Directory (Locked);
         Write_Binary_File (Join (Locked, "hidden"), "not empty");
         Mutation :=
           (if Files.File_System.Permissions.Supports_Permissions
            then Files.File_System.Permissions.Testing.Set_Permissions (Locked, 0)
            else (Success => False, others => <>));
         if not Files.File_System.Permissions.Supports_Permissions then
            Files_Suite.Support.Skip ("Test_Recursive_Folder_Size", "this host has no POSIX permissions to set");
         else
            Assert (Mutation.Success, "the size root is made unreadable");
         end if;
         if Mutation.Success then
            begin
               Ada.Directories.Start_Search (Search, Locked, "");
               Started := True;
               if Ada.Directories.More_Entries (Search) then
                  Ada.Directories.Get_Next_Entry (Search, Dir_Item);
               end if;
               Ada.Directories.End_Search (Search);
               Started := False;
            exception
               when others =>
                  Denied := True;
                  if Started then
                     begin
                        Ada.Directories.End_Search (Search);
                     exception
                        when others => null;
                     end;
                     Started := False;
                  end if;
            end;

            Guarded := Files.File_System.Directory_Size (Locked);
            Mutation := Files.File_System.Permissions.Testing.Set_Permissions (Locked, 8#755#);
            Assert (Mutation.Success, "restore the folder-size test root mode");
            if Denied then
               Assert
                 (not Guarded.Available,
                  "an unreadable size root is unavailable, not an empty measurement: unavailable");
               Files_Suite.Support.Assert_Equal
                 (Guarded.Total_Bytes,
                  0,
                  "an unreadable size root is unavailable, not an empty measurement: no bytes");
               Files_Suite.Support.Assert_Equal
                 (Guarded.File_Count,
                  0,
                  "an unreadable size root is unavailable, not an empty measurement: no files");
               Files_Suite.Support.Assert_Equal
                 (Guarded.Item_Count,
                  0,
                  "an unreadable size root is unavailable, not an empty measurement: no items");
               Assert
                 (not Guarded.Capped,
                  "an unreadable size root is unavailable, not an empty measurement: not capped");
            else
               Files_Suite.Support.Skip
                 ("Test_Recursive_Folder_Size", "this host reads a folder whose permissions were removed");
            end if;
         end if;
         Project_Tools.Files.Delete_Tree (Locked);
      exception
         when others =>
            if Started then
               begin
                  Ada.Directories.End_Search (Search);
               exception
                  when others => null;
               end;
            end if;
            Mutation := Files.File_System.Permissions.Testing.Set_Permissions (Locked, 8#755#);
            Project_Tools.Files.Delete_Tree (Locked);
            raise;
      end;

      Load := Files_Suite.Listings.Load_Directory (Root, Settings);
      Files.Model.Initialize (Model, Root, Load.Items, Root);
      Select_Name (Model, "tree");
      Files.Model.Info_Pane.Toggle_Info_Pane (Model);
      Files.Controller.Testing.Cancel_Folder_Scan (Model);
      Files.Application.Window_Polls.Update_Folder_Size (Model);

      --  The measurement now runs in a helper off the UI path; drive it to
      --  completion and publish it, as the frame loop would, before snapshotting.
      Drain_Folder_Sizes (Model);

      declare
         Snapshot : constant Files.Rendering.View_Snapshot :=
           Files.Rendering.Build_Snapshot (Model, Settings);
         Frame    : constant Files.Rendering.Frame_Commands :=
           Files.Rendering.Build_Frame_Commands (Snapshot, 1400, 1000, 20);
         Label    : constant String := Files.Localization.Text ("info.folder_size");
         Found    : Boolean := False;
      begin
         Assert
           (Snapshot.Selected_Info.Element (1).Folder_Size.Available,
            "the info snapshot carries the measured folder size");
         Files_Suite.Support.Assert_Equal
           (Snapshot.Selected_Info.Element (1).Folder_Size.Total_Bytes,
            10,
            "the info snapshot folder-size total is correct");
         for Command of Frame.Text loop
            if Ada.Strings.Fixed.Index (To_String (Command.Text), Label) > 0 then
               Found := True;
            end if;
         end loop;
         Assert (Found, "the info pane emits the folder-size row for a selected directory");
      end;
   end Test_Recursive_Folder_Size;
