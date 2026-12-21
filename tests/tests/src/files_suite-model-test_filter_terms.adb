with Files.File_System.Search;
with Ada.Directories;
with Files.Filter_Terms;
with Files.Model.Filtering;
with Files_Suite.Listings;
separate (Files_Suite.Model)
   procedure Test_Filter_Terms (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Filter_Terms.Item_Type;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model    : Files.Model.Window_Model;
      Load     : Files.File_System.Directory_Load_Result;
      Terms    : constant Files.Filter_Terms.Terms := Files.Filter_Terms.Parse ("old  size>10M notes type:image");

      function Shown (Filter : String) return Natural is
      begin
         Files.Model.Filtering.Set_Filter (Model, Filter);
         return Files.Model.Visible_Count (Model);
      end Shown;
   begin
      Assert (To_String (Terms.Name) = "old notes", "the words that are no terms are the name");
      Assert (Terms.Min_Size = 10 * 1024 * 1024 and then Terms.Max_Size = -1, "size>10M is a lower bound");
      Assert (Terms.Of_Type = Files.Filter_Terms.Image_Type, "type:image asks for images");
      Assert (To_String (Files.Filter_Terms.Parse ("size>lots").Name) = "size>lots",
              "a term that does not read is part of the name");
      Assert (not Files.Filter_Terms.Has_Terms (Files.Filter_Terms.Parse ("plain name")), "a name has no terms");

      Reset_Root;
      Write_Filler_File (Join (Root, "big.bin"), 'x', 4096);
      Write_File (Join (Root, "small.txt"), "abc");
      Write_File (Join (Root, "photo.png"), "not really");
      Ada.Directories.Create_Path (Join (Root, "sub"));
      Load := Files_Suite.Listings.Load_Directory (Root, Settings);
      Files.Model.Initialize (Model, Root, Load.Items, Root);

      Files_Suite.Support.Assert_Equal (Shown ("size>1k"), 1, "size>1k keeps the one large file");
      Files_Suite.Support.Assert_Equal (Shown ("size<1k"), 2, "size<1k keeps the small files, not the folder");
      Files_Suite.Support.Assert_Equal (Shown ("type:folder"), 1, "type:folder keeps the folder");
      Files_Suite.Support.Assert_Equal (Shown ("type:image"), 1, "type:image keeps the picture");
      Files_Suite.Support.Assert_Equal (Shown ("type:file"), 3, "type:file keeps every file");
      Files_Suite.Support.Assert_Equal (Shown ("small size<1k"), 1, "a name and a term both apply");
      Files_Suite.Support.Assert_Equal (Shown ("modified<1d"), 4, "everything was changed today");
      Files_Suite.Support.Assert_Equal (Shown ("modified>1d"), 0, "nothing is older than a day");
      Files_Suite.Support.Assert_Equal (Shown (""), 4, "no filter shows everything");

      declare
         Search : constant Files.File_System.Search.Recursive_Search_Result :=
           Files_Suite.Listings.Search_Names (Root, "type:image", Settings);
      begin
         Files_Suite.Support.Assert_Equal (Natural (Search.Items.Length), 1, "a search applies the terms too");
      end;
   end Test_Filter_Terms;
