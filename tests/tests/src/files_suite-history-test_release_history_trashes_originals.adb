with Files.Operations.Paste.Testing;
with Files.Operations.History;
with Files.Operations.History.Testing;
with Files.Model.Jobs;
with Files.Operations.Paste;
with Files.File_System_Types;
with Files_Suite.Listings;
with Files.Operation_Results;
with Files_Suite.Support.Guards;
separate (Files_Suite.History)
   --  A window that closes ends its history: an original a paste replaced,
   --  kept hidden only so Undo could put it back, goes to the system trash
   --  under its own name instead of staying hidden in its folder.
   procedure Test_Release_History_Trashes_Originals (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings    : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Trash_Home  : constant String := Root & "_release_history_xdg";
      Src_Dir     : constant String := Join (Root, "release-src");
      Dest_Dir    : constant String := Join (Root, "release-dest");
      Dest        : constant String := Join (Dest_Dir, "report.txt");
      Actions     : Files.Paste.Resolved_Action_Vectors.Vector;
      Model       : aliased Files.Model.Window_Model;
      Paste       : Files_Suite.Support.Guards.Paste_Guard (Model'Access);
      pragma Unreferenced (Paste);
      Step        : Files.Operation_Results.Operation_Result;
      Environment : Files_Suite.Support.Guards.Environment_Guard;
      In_Trash    : Boolean := False;
   begin
      Files_Suite.Support.Guards.Save (Environment, "XDG_DATA_HOME");
      Files_Suite.Support.Guards.Save (Environment, "FILES_TRASH_BACKEND");
      Reset_Root;
      Project_Tools.Files.Delete_Tree (Trash_Home);
      Ada.Environment_Variables.Set ("XDG_DATA_HOME", Trash_Home);
      Ada.Environment_Variables.Set ("FILES_TRASH_BACKEND", "xdg");
      Ada.Directories.Create_Path (Src_Dir);
      Ada.Directories.Create_Path (Dest_Dir);
      Write_File (Join (Src_Dir, "report.txt"), "new");
      Write_File (Dest, "old");
      Actions.Append
        (Files.Paste.Resolved_Action'
           (Source_Path => To_Unbounded_String (Join (Src_Dir, "report.txt")),
            Dest_Path   => To_Unbounded_String (Dest),
            Skip        => False,
            Replaced    => True));
      Files.Model.Initialize
        (Model, Dest_Dir, Files_Suite.Listings.Load_Directory (Dest_Dir, Settings).Items, Root);
      Files.Operations.Paste.Testing.Begin_Paste_Execution (Model, Actions, Files.File_System_Types.Drop_Copy);
      Step := Files.Job_Drivers.Foreground.Advance (Model, Settings, 8);
      Files_Suite.Support.Assert_Equal (Step.Status, Files.Operation_Results.Operation_Success,
                                        "the replacing paste runs");
      Assert (Files.Model.History.Undo_Available (Model), "and can be undone");

      Files.Operations.History.Release_History (Model);
      Assert (not Files.Model.History.Undo_Available (Model), "the history ends");
      for Item of
        Files_Suite.Listings.Load_Directory (Files.File_System.Trash.Trash_Files_Directory, Settings).Items
      loop
         In_Trash := In_Trash
           or else (Ada.Strings.Fixed.Index (To_String (Item.Name), "report") > 0
                    and then File_Has_Bytes (To_String (Item.Full_Path), "old"));
      end loop;
      Assert (In_Trash, "the replaced original is in the trash");
      for Item of Files_Suite.Listings.Load_Directory (Dest_Dir, Settings).Items loop
         Assert (To_String (Item.Name) = "report.txt", "nothing else stays in its folder: " & To_String (Item.Name));
      end loop;

      --  A window closing mid-paste (Controller.End_Window): what the
      --  paste did so far reaches the history first, then the history ends
      --  -- so the original its first Replace preserved goes to the trash
      --  too, not left in a hidden stage beside the copy.
      Project_Tools.Files.Delete_Tree (Trash_Home);
      Reset_Root;
      Ada.Directories.Create_Path (Src_Dir);
      Ada.Directories.Create_Path (Dest_Dir);
      Write_File (Join (Src_Dir, "report.txt"), "new");
      Write_File (Join (Src_Dir, "second.txt"), "second new");
      Write_File (Dest, "old");
      Write_File (Join (Dest_Dir, "second.txt"), "second old");
      Actions.Append
        (Files.Paste.Resolved_Action'
           (Source_Path => To_Unbounded_String (Join (Src_Dir, "second.txt")),
            Dest_Path   => To_Unbounded_String (Join (Dest_Dir, "second.txt")),
            Skip        => False,
            Replaced    => True));
      Files.Model.Initialize
        (Model, Dest_Dir, Files_Suite.Listings.Load_Directory (Dest_Dir, Settings).Items, Root);
      Files.Operations.History.Testing.Clear_Undo (Model);
      Files.Operations.Paste.Testing.Begin_Paste_Execution (Model, Actions, Files.File_System_Types.Drop_Copy);
      Step := Files.Job_Drivers.Foreground.Advance (Model, Settings, 1);
      Assert (Files.Model.Jobs.Foreground_Job_Is_Active (Model) and then File_Has_Bytes (Dest, "new"),
              "the paste replaced its first item and is still running");
      declare
         Live : Files.Settings.Settings_Model := Settings;
      begin
         Files.Controller.End_Window (Model, Live, "", 0, 0);
      end;
      Assert (not Files.Model.Jobs.Foreground_Job_Is_Active (Model), "closing the window ends the paste");
      Assert (not Files.Model.History.Undo_Available (Model), "and the history");
      In_Trash := False;
      for Item of
        Files_Suite.Listings.Load_Directory (Files.File_System.Trash.Trash_Files_Directory, Settings).Items
      loop
         In_Trash := In_Trash
           or else (Ada.Strings.Fixed.Index (To_String (Item.Name), "report") > 0
                    and then File_Has_Bytes (To_String (Item.Full_Path), "old"));
      end loop;
      Assert (In_Trash, "the original the paste replaced before the window closed is in the trash");
      declare
         Search : Ada.Directories.Search_Type;
         Found  : Ada.Directories.Directory_Entry_Type;
      begin
         --  Hidden entries too: a preserved original waits in a hidden stage.
         Ada.Directories.Start_Search (Search, Dest_Dir, "");
         while Ada.Directories.More_Entries (Search) loop
            Ada.Directories.Get_Next_Entry (Search, Found);
            declare
               Name : constant String := Ada.Directories.Simple_Name (Found);
            begin
               Assert (Name in "." | ".." | "report.txt" | "second.txt",
                       "no preserved original stays hidden in its folder: " & Name);
            end;
         end loop;
         Ada.Directories.End_Search (Search);
      end;
      Project_Tools.Files.Delete_Tree (Trash_Home);
      Reset_Root;
   end Test_Release_History_Trashes_Originals;
