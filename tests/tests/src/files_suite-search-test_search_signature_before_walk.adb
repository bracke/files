with Files.File_System.Search.Testing;

separate (Files_Suite.Search)
   --  A search's results carry the root's signature as the search began, so
   --  an entry the root gains while the walk runs leaves them stale: the
   --  watch then reads them again rather than count them as holding it.
   procedure Test_Search_Signature_Before_Walk (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Search_Root : constant String := Join (Root, "signature-search");
      Settings    : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;

      --  The walk, with an entry made in the root after it was listed, as
      --  one made while a long walk runs below it.
      function Walk return Files.File_System.Search.Recursive_Search_Result is
         Found : constant Files.File_System.Search.Recursive_Search_Result :=
           Files.File_System.Search.Testing.Search_Names
             (Search_Root, "foo", Files.Settings.Classification_Of (Settings),
              Files.Settings.Listing_Options_Of (Settings));
      begin
         Write_File (Join (Search_Root, "foo-late.txt"), "late");
         return Found;
      end Walk;
   begin
      Reset_Root;
      Ada.Directories.Create_Path (Search_Root);
      Write_File (Join (Search_Root, "foo.txt"), "early");
      declare
         Shown : constant Files.File_System.Search.Folder_Search_Result :=
           Files.File_System.Search.Testing.Search_Folder_With (Search_Root, Walk'Access);
      begin
         Assert (Shown.Success, "the search answers");
         Files_Suite.Support.Assert_Equal
           (Natural (Shown.Items.Length), 1, "the results lack the entry made while the walk ran");
         Assert
           (Files.File_System.Detect_Directory_Change (Shown.Signature, Search_Root).Changed,
            "an entry made while the walk ran leaves the results' signature stale");
      end;
   end Test_Search_Signature_Before_Walk;
