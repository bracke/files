with Files_Suite.Support.Models;
with Files.File_System.Search.Testing;
with Files.Refresh.Testing;
with Files.Model.Jobs;
with Files.Model.Filtering;
with Files_Suite.Listings;
with Files.UI_Types;
with Files.Operation_Results;
with Files_Suite.Support.Guards;
with Files.Text_Basics;
with Files.Operations.Editing;

separate (Files_Suite.Search)
   --  Reaching the match cap shows the first matches with the truncated
   --  notice instead of failing the search, in a helper, as the window runs
   --  it. Exactly as many matches as the cap is a complete answer, even with
   --  a folder (an empty one) still to walk once the cap is reached. An
   --  operation among the results searches them again, still capped: the
   --  notice stays; listing the folder again clears it. One content search
   --  and one name search: each reads every one of the cap's files. The cap
   --  is lowered for the test, here and in its helpers, so it writes and
   --  searches fifty files rather than ten thousand (minutes on Windows).
   procedure Test_Search_Match_Cap (T : in out AUnit.Test_Cases.Test_Case'Class) is
      Test_Cap : constant := 50;
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model    : aliased Files.Model.Window_Model;
      Paste : Files_Suite.Support.Guards.Paste_Guard (Model'Access);
      pragma Unreferenced (Paste);
      Step     : Files.Operation_Results.Operation_Result;
      Search   : Files.File_System.Search.Recursive_Search_Result;
      Cap : Natural;
   begin
      Files_Suite.Support.Assert_Equal
        (Files.File_System.Search.Testing.Max_Search_Results, 10_000, "a search keeps ten thousand matches");
      Files.File_System.Search.Testing.Cap_Results (Test_Cap);
      Cap := Files.File_System.Search.Testing.Max_Search_Results;
      Files_Suite.Support.Assert_Equal (Cap, Test_Cap, "the suite lowers the search cap");
      Reset_Root;
      for Index in 1 .. Cap loop
         Write_Binary_File (Join (Root, "needle-" & Files.Text_Basics.Natural_Text (Index) & ".txt"), "needle");
      end loop;
      Ada.Directories.Create_Directory (Join (Root, "empty-folder"));
      Search := Files_Suite.Listings.Search_Names (Root, "needle", Settings);
      Assert (Search.Success and then not Search.Truncated and then not Search.Incomplete,
              "exactly the cap's matches, and an empty folder left to walk, is a complete answer");
      Files_Suite.Support.Assert_Equal
        (Natural (Search.Items.Length), Cap, "every match is kept");
      Files_Suite.Support.Assert_Equal
        (Search.Looked_At, Cap + 1, "and it says it looked at every file and the folder");
      Write_Binary_File
        (Join (Root, "needle-" & Files.Text_Basics.Natural_Text (Cap + 1) & ".txt"),
         "needle");
      Search := Files_Suite.Listings.Search_Names (Root, "needle", Settings);
      Assert (Search.Success and then Search.Truncated and then not Search.Incomplete,
              "one match past the cap truncates the name search");
      Files_Suite.Support.Assert_Equal
        (Natural (Search.Items.Length), Cap, "the first matches are kept");
      --  The content search, in the background as the window runs it.
      Files_Suite.Support.Models.Open_Folder (Model, Root, Settings);
      Files.Model.Filtering.Set_Filter (Model, "needle");
      Step := Complete_Operation
        (Model, Settings, Operation_Commands.Run_Search (Model, Settings, Files.UI_Types.Search_Contents));
      Assert (Step.Status = Files.Operation_Results.Operation_Success
              and then Files.Model.Filtering.Search_Results_Are_Active (Model),
              "a capped content search succeeds");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Item_Count (Model), Cap, "and shows the capped matches");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Last_Error_Key (Model), "search.truncated", "with the truncated notice");

      --  The name search, and operations among its results.
      Files_Suite.Support.Models.Open_Folder (Model, Root, Settings);
      Files.Model.Filtering.Set_Filter (Model, "needle");
      Step := Complete_Operation
        (Model, Settings, Operation_Commands.Run_Search (Model, Settings, Files.UI_Types.Search_Names));
      Assert (Step.Status = Files.Operation_Results.Operation_Success
              and then Files.Model.Filtering.Search_Results_Are_Active (Model),
              "a capped name search succeeds");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Item_Count (Model), Cap, "and shows the capped matches");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Last_Error_Key (Model), "search.truncated", "the capped results say so");

      --  A rename among them: the results are searched again in the
      --  background, and the renamed item's old name is gone from them.
      Files.Model.Selection.Select_Visible (Model, 1);
      declare
         Old_Name : constant String := Files.Model.Selection.Selected_Name (Model);
      begin
         Files.Model.Rename.Toggle (Model);
         Files.Model.Rename.Set_Text (Model, "needle-renamed.txt");
         Step := Files.Operations.Editing.Commit_Rename (Model, Settings);
         Files_Suite.Support.Assert_Equal (Step.Status, Files.Operation_Results.Operation_Success, "a result renames");
         Files_Suite.Operations_Support.Await_Replaced (Model, Settings, "the rename's search again");
         Assert (Files.Model.Filtering.Search_Results_Are_Active (Model), "the renamed results are still results");
         Assert (Files.Model.Visible_Index_Of (Model, Join (Root, Old_Name)) = 0,
                 "the item renamed is no longer listed by its old name " & Old_Name);
      end;
      Files_Suite.Support.Assert_Equal
        (Files.Model.Last_Error_Key (Model), "search.truncated",
         "searched again after a rename, they still say they are cut short");

      --  A duplicate among them, through its helper, which searches them
      --  again itself: once its results are shown, no read is left to run.
      Files.Model.Selection.Select_Visible (Model, 1);
      declare
         Entries   : constant Natural := Natural (Files_Suite.Listings.Load_Directory (Root, Settings).Items.Length);
         Installed : constant Natural := Files.Refresh.Testing.Listings_Installed;
      begin
         Step := Complete_Operation (Model, Settings, Operation_Commands.Duplicate_Selected (Model, Settings));
         Files_Suite.Support.Assert_Equal
           (Step.Status, Files.Operation_Results.Operation_Success, "a result duplicates");
         Files_Suite.Support.Assert_Equal
           (Natural (Files_Suite.Listings.Load_Directory (Root, Settings).Items.Length), Entries + 1,
            "the duplicate is made on disk");
         Assert (Files.Refresh.Testing.Listings_Installed /= Installed,
                 "the helper's searched results are installed, not dropped");
      end;
      --  Asked before any wait: the helper's own results are installed as
      --  the job ends, so no background search starts after it.
      Assert (not Files_Suite.Operations_Support.Background_Read (Model),
              "the duplicate's helper shows its own search, and starts no second one");
      Assert (Files.Model.Filtering.Search_Results_Are_Active (Model), "the duplicate's results are shown");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Last_Error_Key (Model), "search.truncated",
         "searched again after a duplicate, they still say they are cut short");

      --  A search that looked at very much is not run again: the helper
      --  leaves the results to the window, which reads what is shown, with
      --  the new item, though the cap has no room for it.
      Files.Model.Filtering.Note_Looked_At (Model, 100_000);
      Assert (not Files.Model.Filtering.Search_Was_Wide (Model), "100,000 looked at is searched again");
      Files.Model.Filtering.Note_Looked_At (Model, 100_001);
      Assert (Files.Model.Filtering.Search_Was_Wide (Model), "more is not");
      Files.Model.Selection.Select_Visible (Model, 1);
      Step := Complete_Operation (Model, Settings, Operation_Commands.Duplicate_Selected (Model, Settings));
      Files_Suite.Support.Assert_Equal
        (Step.Status, Files.Operation_Results.Operation_Success, "a wide search's result duplicates");
      if Files_Suite.Operations_Support.Background_Read (Model) then
         Files_Suite.Operations_Support.Await_Replaced (Model, Settings, "the shown results read again");
      end if;
      Files_Suite.Support.Assert_Equal
        (Files.Model.Item_Count (Model), Cap + 1, "the results stay, and the duplicate is among them");
      Assert (Files.Model.Filtering.Search_Was_Wide (Model), "and the next operation does not search either");

      --  The folder listed again: no results, no notice.
      Files.Model.Filtering.Clear_Filter (Model);
      Files_Suite.Support.Discard (Files.Operations.Refresh (Model, Settings));
      Files_Suite.Operations_Support.Await_Replaced (Model, Settings, "the folder listed again");
      Assert (not Files.Model.Filtering.Search_Results_Are_Active (Model), "the folder is listed again");
      --  What is shown is the folder's own listing, not the results left
      --  in place: every entry, past the cap, and among them one no search
      --  for "needle" finds. (Every match lies in the root itself: the
      --  walk takes a folder's own entries before its subfolders', so the
      --  cap is reached before any nested match.)
      Files_Suite.Support.Assert_Equal
        (Files.Model.Item_Count (Model), Natural (Files_Suite.Listings.Load_Directory (Root, Settings).Items.Length),
         "every entry of the folder is shown");
      Assert (Files.Model.Item_Count (Model) > Cap,
              "more than the capped results");
      Assert (Files.Model.Visible_Index_Of (Model, Join (Root, "empty-folder")) > 0,
              "and an entry the search never matched");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Last_Error_Key (Model), "", "and the search's notice is gone");
      Files.File_System.Search.Testing.Restore_Result_Cap;
   exception
      when others =>
         Files.File_System.Search.Testing.Restore_Result_Cap;
         raise;
   end Test_Search_Match_Cap;
