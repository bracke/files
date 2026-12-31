with Files_Suite.Listings;
separate (Files_Suite.Thumbnails)
   --  The background listing shows a folder with nothing in it, not even a
   --  hidden file but a file manager's own notes, with the empty-folder icon;
   --  the listing the window waits on does not look inside folders.
   procedure Test_Empty_Folders_Marked (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;

      Shown    : Files.Settings.Settings_Model := Settings;

      function Icon_Of (Load : Files.File_System.Directory_Load_Result; Name : String) return String is
      begin
         for Item of Load.Items loop
            if To_String (Item.Name) = Name then
               return To_String (Item.Icon_Id);
            end if;
         end loop;
         return "(not listed)";
      end Icon_Of;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Join (Root, "empty"));
      Ada.Directories.Create_Path (Join (Root, "with-file"));
      Write_File (Join (Join (Root, "with-file"), "note.txt"), "text");
      Ada.Directories.Create_Path (Join (Root, "with-hidden"));
      Write_File (Join (Join (Root, "with-hidden"), ".hidden"), "text");
      Ada.Directories.Create_Path (Join (Join (Root, "with-folder"), "inner"));
      Ada.Directories.Create_Path (Join (Root, "with-notes"));
      Write_File (Join (Join (Root, "with-notes"), ".DS_Store"), "x");
      Write_File (Join (Join (Root, "with-notes"), ".directory"), "x");
      Ada.Directories.Create_Path (Join (Root, "with-both"));
      Write_File (Join (Join (Root, "with-both"), ".DS_Store"), "x");
      Write_File (Join (Join (Root, "with-both"), ".hidden"), "x");
      Shown.Show_Hidden_Files := True;
      declare
         All_Shown : constant Files.File_System.Directory_Load_Result :=
           Files_Suite.Listings.Load_Directory_Generating_Thumbnails (Root, Shown);
         Load : constant Files.File_System.Directory_Load_Result :=
           Files_Suite.Listings.Load_Directory_Generating_Thumbnails (Root, Settings);
         Waited : constant Files.File_System.Directory_Load_Result :=
           Files_Suite.Listings.Load_Directory_Deferring_Thumbnails (Root, Settings);
      begin
         Files_Suite.Support.Assert_Equal (Icon_Of (Load, "empty"), "folder-empty", "an empty folder looks empty");
         Files_Suite.Support.Assert_Equal (Icon_Of (Load, "with-file"), "folder", "a folder with a file does not");
         Files_Suite.Support.Assert_Equal
           (Icon_Of (Load, "with-hidden"), "folder", "a folder with only a hidden file does not");
         Files_Suite.Support.Assert_Equal
           (Icon_Of (Load, "with-notes"), "folder-empty", "a folder with only a file manager's notes looks empty");
         Files_Suite.Support.Assert_Equal
           (Icon_Of (Load, "with-both"), "folder", "a folder with another hidden file beside them does not");
         Files_Suite.Support.Assert_Equal
           (Icon_Of (All_Shown, "with-notes"), "folder", "nor one whose notes are shown, as hidden files are");
         Files_Suite.Support.Assert_Equal
           (Icon_Of (Load, "with-folder"), "folder", "a folder with only a folder does not");
         Files_Suite.Support.Assert_Equal
           (Icon_Of (Waited, "empty"), "folder", "the listing the window waits on does not look inside folders");
      end;
   end Test_Empty_Folders_Marked;
