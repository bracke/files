with Ada.Environment_Variables;
with Files.File_System.Search;
with Files.Model.Filtering;
with Files.Operations.Editing;
with Files.Quick_Look.Preparation;
with Files.Refresh;
with Files_Suite.Listings;
with Files_Suite.Support.Guards;
with Files_Suite.Support.Models;

separate (Files_Suite.Search)
   --  Results read again rather than searched for stay what the search found:
   --  those in a renamed folder under its new name, those deleted back after
   --  an Undo, those in a hidden folder hidden. A search below a folder
   --  named through a link finds what is in it, one below a folder that is
   --  gone says so. An expression is tried over a whole file, and Quick Look
   --  shows the line found however long the lines before it are.
   procedure Test_Results_Read_Again (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      LF          : constant Character := ASCII.LF;
      Trash_Home  : constant String := Root & "_xdg_data";
      Data_Home   : Files_Suite.Support.Guards.Environment_Guard;
      Home        : Files_Suite.Support.Guards.Environment_Guard;
      Backend     : Files_Suite.Support.Guards.Environment_Guard;
      Settings    : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model       : aliased Files.Model.Window_Model;
      Paste       : Files_Suite.Support.Guards.Paste_Guard (Model'Access);
      pragma Unreferenced (Paste);
      Result      : Files.Operation_Results.Operation_Result;
      Old         : constant String := Join (Root, "old");

      function Shown (Path : String) return Boolean is (Files.Model.Visible_Index_Of (Model, Path) /= 0);

      function Names_Found (Query : String) return Natural is
        (Natural (Files_Suite.Listings.Search_Names (Root, Query, Settings).Items.Length));

      procedure Check_Folders is
         Link : constant String := Join (Root, "link");
      begin
         Files_Suite.Support.Assert_Equal (Names_Found ("in:" & Old & " old"), 1, "the folder named is searched");
         Files_Suite.Support.Assert_Equal
           (Names_Found ("in:" & Join (Join (Old, ".."), "old") & " old"), 1, "named with a .. too");
         if Hostkit.Fs.Create_Link (Old, Link) then
            Files_Suite.Support.Assert_Equal (Names_Found ("in:" & Link & " old"), 1, "and through a link");
            Assert (Hostkit.Fs.Delete_Link (Link), "remove the test link");
         else
            Files_Suite.Support.Disk.Link_Not_Made ("Test_Results_Read_Again");
         end if;

         Files_Suite.Support.Models.Open_Folder (Model, Root, Settings, Home => Root);
         Files.Model.Filtering.Set_Filter (Model, "in:" & Join (Root, "gone") & " old");
         Result := Operation_Commands.Run_Search (Model, Settings, Files.UI_Types.Search_Names);
         --  The search that fails, then the folder listed again.
         for Pass in 1 .. 1_000 loop
            exit when not Files_Suite.Operations_Support.Background_Read (Model);
            if not Files.Refresh.Advance (Model, Settings) then
               delay 0.02;
            end if;
         end loop;
         Assert (not Files.Model.Filtering.Search_Results_Are_Active (Model), "the folder is shown again");
         Files_Suite.Support.Assert_Equal
           (Files.Model.Last_Error_Key (Model), "error.search.folder", "a folder that is not there is said");
      end Check_Folders;

      procedure Check_Renamed_Folder is
         Renamed : constant String := Join (Root, "renamed");
      begin
         Files_Suite.Support.Models.Open_Folder (Model, Root, Settings, Home => Root);
         Search_In_Background (Model, Settings, "old");
         Files_Suite.Support.Assert_Equal (Files.Model.Item_Count (Model), 2, "a folder and a file in it are found");
         Files.Model.Filtering.Note_Looked_At (Model, 100_001);
         Assert (Files.Model.Selection.Select_By_Path (Model, Old), "the folder is chosen");
         Files.Model.Rename.Toggle (Model);
         Files.Model.Rename.Set_Text (Model, "renamed");
         Result := Files.Operations.Editing.Commit_Rename (Model, Settings);
         Await_Replaced (Model, Settings, "the shown results read again");
         Assert (Shown (Renamed) and then Shown (Join (Renamed, "old.txt")),
                 "what is in a renamed folder stays among the results");
      end Check_Renamed_Folder;

      procedure Check_Undo is
         Path : constant String := Join (Root, "one.txt");
      begin
         Files_Suite.Support.Models.Open_Folder (Model, Root, Settings, Home => Root);
         Search_In_Background (Model, Settings, "word", Files.UI_Types.Search_Contents);
         Files_Suite.Support.Assert_Equal (Files.Model.Item_Count (Model), 2, "two files have the word");
         Assert (Files.Model.Selection.Select_By_Path (Model, Path), "one is chosen");
         Result := Complete_Operation (Model, Settings, Operation_Commands.Delete_Selected (Model, Settings));
         Await_View (Model, Settings);
         Assert (not Shown (Path) and then Files.Model.Item_Count (Model) = 1, "deleted, it is no result");
         Write_File (Join (Root, "late.txt"), "word");
         Result := Complete_Operation (Model, Settings, Operation_Commands.Undo_Last (Model, Settings));
         Files_Suite.Support.Assert_Equal
           (Result.Status, Files.Operation_Results.Operation_Success, "the deletion is undone");
         Await_View (Model, Settings);
         Assert (Path_Exists (Path) and then Shown (Path) and then Files.Model.Item_Count (Model) = 2,
                 "brought back, it is a result again, with no search");
         Assert ((for all Item of Files.Model.Filtering.Results (Model) => Item.Found.Number = 1),
                 "and says where the word is");
      end Check_Undo;

      procedure Check_Hidden is
         Deep : constant String := Join (Join (Root, ".conf"), "deep.txt");
      begin
         Ada.Directories.Create_Path (Join (Root, ".conf"));
         Write_File (Deep, "word");
         Settings.Show_Hidden_Files := True;
         Files_Suite.Support.Models.Open_Folder (Model, Root, Settings, Home => Root);
         Search_In_Background (Model, Settings, "word", Files.UI_Types.Search_Contents);
         Assert (Shown (Deep), "a file in a hidden folder is found");
         Settings.Show_Hidden_Files := False;
         Files.Model.Reapply_Listing_Settings (Model, Settings, Reclassify => False);
         Assert (not Shown (Deep), "hidden files hidden, it goes");
         Result := Files.Refresh.Start (Model, Settings, Force => True, Search_Again => True, Shown_Only => True);
         Await_Replaced (Model, Settings, "the results read again");
         Assert (not Shown (Deep) and then Shown (Join (Root, "two.txt")),
                 "read again with hidden files hidden, it is not shown");
      end Check_Hidden;

      procedure Check_Expressions is
         Text : Unbounded_String;

         function Find (Query : String) return Files.File_System.Search.Recursive_Search_Result is
           (Files_Suite.Listings.Search_Contents (Join (Root, "lines"), Query, Settings));
      begin
         Ada.Directories.Create_Path (Join (Root, "lines"));
         for Line in 1 .. 700 loop
            Append (Text, 80 * 'x' & LF);
         end loop;
         Append (Text, "a MARK here" & LF);
         Write_Binary_File (Join (Join (Root, "lines"), "many.txt"), To_String (Text));
         declare
            Search : constant Files.File_System.Search.Recursive_Search_Result := Find ("regex:.*MARK");
         begin
            Files_Suite.Support.Assert_Equal
              (Natural (Search.Items.Length), 1, "an expression that takes long over a file is tried to its end");
            Files_Suite.Support.Assert_Equal (Search.Items (1).Found.Number, 701, "and says the line");
         end;

         --  A match longer than a record holds.
         declare
            Wide : constant Unbounded_String := "data" & 80_000 * 'y';
         begin
            Write_Binary_File (Join (Join (Root, "lines"), "wide.txt"), To_String (Wide));
         end;
         Files_Suite.Support.Models.Open_Folder (Model, Join (Root, "lines"), Settings, Home => Root);
         Search_In_Background (Model, Settings, "regex:data.*", Files.UI_Types.Search_Contents);
         Files_Suite.Support.Assert_Equal (Files.Model.Item_Count (Model), 1, "a very long match is a result");
         Assert (Length (Files.Model.Filtering.Results (Model).First_Element.Found.Match) in 4 .. 256,
                 "its beginning kept");

         --  One line that no number of steps decides is not passed over.
         Write_Binary_File (Join (Join (Root, "lines"), "wide.txt"), To_String (60_000 * 'z'));
         Assert (Find ("regex:.*.*QQ").Incomplete, "a line too long to try says the search is incomplete");
      end Check_Expressions;

      procedure Check_Preview is
         Text  : Unbounded_String;
         Place : constant String := Join (Root, "preview");
      begin
         Ada.Directories.Create_Path (Place);
         for Line in 1 .. 300 loop
            Append (Text, 3_000 * 'x' & LF);
         end loop;
         Append (Text, "the target" & LF & "after" & LF);
         Write_Binary_File (Join (Place, "log.txt"), To_String (Text));
         declare
            Content : constant Files.Quick_Look.Quick_Look_Content :=
              Files.Quick_Look.Preparation.Prepare
                (Files_Suite.Listings.Search_Contents (Place, "target", Settings).Items.First_Element);
         begin
            Assert (Content.First_Line in 102 .. 301, "the part begins less than 200 lines before it");
            Files_Suite.Support.Assert_Equal
              (To_String (Content.Text_Lines (301 - Content.First_Line + 1)), "the target",
               "the line found is shown after very long ones");
         end;

         --  The line before it alone is longer than a preview.
         Write_Binary_File
           (Join (Place, "log.txt"), To_String ("first" & LF & 400_000 * 'x' & LF & "the target" & LF));
         declare
            Content : constant Files.Quick_Look.Quick_Look_Content :=
              Files.Quick_Look.Preparation.Prepare
                (Files_Suite.Listings.Search_Contents (Place, "target", Settings).Items.First_Element);
         begin
            Assert (Content.First_Line = 3 and then To_String (Content.Text_Lines (1)) = "the target",
                    "a line too long to show is left out");
         end;
      end Check_Preview;
   begin
      Files_Suite.Support.Guards.Save (Data_Home, "XDG_DATA_HOME");
      Files_Suite.Support.Guards.Save (Home, "HOME");
      Files_Suite.Support.Guards.Save (Backend, "FILES_TRASH_BACKEND");
      Ada.Environment_Variables.Set ("XDG_DATA_HOME", Trash_Home);
      Ada.Environment_Variables.Set ("HOME", Trash_Home);
      Ada.Environment_Variables.Set ("FILES_TRASH_BACKEND", "xdg");
      Reset_Root;
      Ada.Directories.Create_Path (Old);
      Write_File (Join (Old, "old.txt"), "text");
      Write_File (Join (Root, "one.txt"), "word");
      Write_File (Join (Root, "two.txt"), "word");

      Check_Folders;
      Check_Renamed_Folder;
      Check_Undo;
      Check_Hidden;
      Check_Expressions;
      Check_Preview;
   end Test_Results_Read_Again;
