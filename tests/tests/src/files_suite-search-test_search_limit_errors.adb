with Files.Model.Jobs;
with Files.Model.Filtering;
with Files_Suite.Listings;
with Files.UI_Types;
with Files.Operation_Results;
with Files_Suite.Support.Guards;
separate (Files_Suite.Search)
   procedure Test_Search_Limit_Errors (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model : aliased Files.Model.Window_Model;
      Paste : Files_Suite.Support.Guards.Paste_Guard (Model'Access);
      pragma Unreferenced (Paste);
      Load : Files.File_System.Directory_Load_Result;
      Step : Files.Operation_Results.Operation_Result;
      Child : Unbounded_String;
      Search : Files.File_System.Search.Recursive_Search_Result;
   begin
      Reset_Root;
      Child := To_Unbounded_String (Root);
      for Level in 1 .. 66 loop
         Append (Child, "/d");
         Ada.Directories.Create_Directory (To_String (Child));
      end loop;
      Write_Binary_File (Join (To_String (Child), "needle.txt"), "needle");
      for Background in Boolean loop
         for Contents in Boolean loop
            Load := Files_Suite.Listings.Load_Directory (Root, Settings);
            Files.Model.Initialize (Model, Root, Load.Items, Root);
            Files.Model.Jobs.Set_Background_Transfers (Model, True);
            Files.Model.Filtering.Set_Filter (Model, "needle");
            Files.Model.Jobs.Set_Background_Transfers (Model, Background);
            Step := (if Contents then Operation_Commands.Run_Search (Model, Settings,
              Files.UI_Types.Search_Contents)
                     else Operation_Commands.Run_Search (Model, Settings, Files.UI_Types.Search_Names));
            Step := Complete_Operation (Model, Settings, Step, Expect_Helper => Background);
            Files_Suite.Support.Assert_Equal
              (Step.Status,
               Files.Operation_Results.Operation_Success,
               "a skipped deep subtree still shows the search's answer: status");
            Files_Suite.Support.Assert_Equal
              (Files.Model.Last_Error_Key (Model),
               "search.truncated",
               "a skipped deep subtree still shows the search's answer: the truncated notice");
            Files_Suite.Support.Assert_Equal
              (Files.Model.Item_Count (Model),
               0,
               "a skipped deep subtree still shows the search's answer: nothing found above it");
            Assert
              (Files.Model.Filtering.Search_Results_Are_Active (Model),
               "a skipped deep subtree still shows the search's answer: results active");
         end loop;
      end loop;
      Reset_Root;
      Write_Binary_File (Join (Root, "needle-a.txt"), "needle");
      Search := Files_Suite.Listings.Search_Names (Root, "needle", Settings, Max_Items => 1);
      Assert (Search.Success and then Natural (Search.Items.Length) = 1 and then not Search.Truncated,
              "an exact final match limit is complete when nothing remains to scan");
      Write_Binary_File (Join (Root, "needle-b.txt"), "needle");
      Search := Files_Suite.Listings.Search_Names (Root, "needle", Settings, Max_Items => 1);
      Assert (Search.Success and then Search.Truncated and then Natural (Search.Items.Length) = 1,
              "an additional skipped entry keeps the matches found and marks the search truncated");
      for Background in Boolean loop
         for Oversized in Boolean loop
            Reset_Root;
            declare
               Bytes : String (1 .. 64 * 1024 + (if Oversized then 1 else 0)) := [others => 'a'];
            begin
               Bytes (Bytes'Last - 5 .. Bytes'Last) := "needle";
               Write_Binary_File (Join (Root, "large.txt"), Bytes);
            end;
            Load := Files_Suite.Listings.Load_Directory (Root, Settings);
            Files.Model.Initialize (Model, Root, Load.Items, Root);
            Files.Model.Jobs.Set_Background_Transfers (Model, True);
            Files.Model.Filtering.Set_Filter (Model, "needle");
            Files.Model.Jobs.Set_Background_Transfers (Model, Background);
            Step := Complete_Operation
              (Model, Settings, Operation_Commands.Run_Search (Model, Settings, Files.UI_Types.Search_Contents),
                Expect_Helper => Background);
            Assert (Step.Status = Files.Operation_Results.Operation_Success
                    and then (if Oversized
                              then Files.Model.Last_Error_Key (Model) = "search.incomplete"
                                and then Files.Model.Visible_Count (Model) = 0
                              else Files.Model.Visible_Count (Model) = 1),
                    "content reads distinguish a complete byte boundary from omitted bytes in helpers too");
         end loop;
      end loop;
   end Test_Search_Limit_Errors;
