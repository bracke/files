with Files.Model.Jobs;
with Files.File_System.Search.Testing;
with Files.File_System.Search;
with Files.Model.Filtering;
with Files_Suite.Listings;
with Files.UI_Types;
with Files.Text_Encoding;
with Files.Operation_Results;
with Files.Commands.Status;
with Files_Suite.Support.Models;
separate (Files_Suite.Search)
   procedure Test_Content_Search_Operation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Search_Root : constant String := Join (Root, "content-search");
      Nested      : constant String := Join (Search_Root, "nested");
      Model    : Files.Model.Window_Model;
      Load     : Files.File_System.Directory_Load_Result;
      Routed   : Files.Controller.Controller_Result;
      Big      : String (1 .. 70_000) := [others => 'a'];
   begin
      --  Pure match seam: case-insensitive substring, binary and empty handled.
      Assert (Files.File_System.Search.Testing.Content_Matches ("The Needle is here", "needle"),
              "content match is case-insensitive");
      Assert (not Files.File_System.Search.Testing.Content_Matches ("nothing relevant", "needle"),
              "content match misses when the query is absent");
      Assert (not Files.File_System.Search.Testing.Content_Matches ("needle", ""),
              "an empty query never matches");
      Assert (not Files.File_System.Search.Testing.Content_Matches ("", "needle"),
              "empty bytes never match");
      Assert
        (not Files.File_System.Search.Testing.Content_Matches ("nee" & Character'Val (0) & "dle needle", "needle"),
         "binary bytes (NUL) are skipped even when the query text is present");

      --  Text that is not UTF-8 is searched as what it says.
      declare
         Nul : constant Character := Character'Val (0);
         --  Text (ASCII) as UTF-16, low byte first when Little.
         function Utf16 (Text : String; Little : Boolean) return String is
            Result : String (1 .. 2 * Text'Length);
         begin
            for I in Text'Range loop
               Result (2 * (I - Text'First) + 1 .. 2 * (I - Text'First) + 2) :=
                 (if Little then Text (I) & Nul else Nul & Text (I));
            end loop;
            return Result;
         end Utf16;
         Le_Bom : constant String := Character'Val (16#FF#) & Character'Val (16#FE#);
         Be_Bom : constant String := Character'Val (16#FE#) & Character'Val (16#FF#);
         --  U+1F600 as a UTF-16LE surrogate pair.
         function U8 (Text : Wide_Wide_String) return String is
           (Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Encode (Text));
         Pair   : constant String :=
           Character'Val (16#3D#) & Character'Val (16#D8#) & Character'Val (16#00#) & Character'Val (16#DE#);
      begin
         Assert (Files.File_System.Search.Testing.Content_Matches (Le_Bom & Utf16 ("a Needle here", True), "needle"),
                 "UTF-16LE text with its byte order mark is searched");
         Assert (Files.File_System.Search.Testing.Content_Matches (Be_Bom & Utf16 ("a Needle here", False), "needle"),
                 "UTF-16BE text with its byte order mark is searched");
         Assert (Files.File_System.Search.Testing.Content_Matches (Utf16 ("log line: needle", True), "NEEDLE"),
                 "UTF-16LE text without a byte order mark is searched");
         Assert (not Files.File_System.Search.Testing.Content_Matches (Le_Bom & Utf16 ("nothing", True), "needle"),
                 "UTF-16 text without the query does not match");
         Files_Suite.Support.Assert_Equal
           (Files.Text_Encoding.Searchable_Text (Le_Bom & Utf16 ("x", True) & Pair),
            "x" & Character'Val (16#F0#) & Character'Val (16#9F#) & Character'Val (16#98#) & Character'Val (16#80#),
            "a UTF-16 surrogate pair decodes to its character");
         Files_Suite.Support.Assert_Equal
           (Files.Text_Encoding.Searchable_Text (Le_Bom & Utf16 ("x", True) & Pair (1 .. 3)), "x",
            "a surrogate pair a read cut short is dropped");
         Assert (Files.File_System.Search.Testing.Content_Matches ("caf" & Character'Val (16#E9#) & " au lait",
           U8 ("CAFÉ")),
                 "Latin-1 text is searched as the characters it says");
         Assert
           (Files.File_System.Search.Testing.Content_Matches
              ("say " & Character'Val (16#93#) & "hi" & Character'Val (16#94#), U8 ("“hi”")),
            "Windows-1252 quotation marks are read as such");
         Files_Suite.Support.Assert_Equal
           (Files.Text_Encoding.Searchable_Text ("caf" & Character'Val (16#C3#) & Character'Val (16#A9#)), U8 ("café"),
            "UTF-8 text is searched as it is");
         Assert
           (Files.File_System.Search.Testing.Content_Matches
              (U8 ("Привет, мир") & Character'Val (16#E9#) & " fin", U8 ("ПРИВЕТ")),
            "UTF-8 text with a stray byte keeps its characters");
         Files_Suite.Support.Assert_Equal
           (Files.Text_Encoding.Searchable_Text ("ok " & Character'Val (16#E9#) & U8 ("é и")),
            U8 ("ok éé и"), "only the stray byte is read as Windows-1252");
         Files_Suite.Support.Assert_Equal
           (Files.Text_Encoding.Searchable_Text ("ok " & Character'Val (16#E9#) & U8 ("é и ") & Character'Val (16#C3#)),
            U8 ("ok éé и "), "UTF-8 with a stray byte drops a character the cut split, not reads it as Windows-1252");
         Files_Suite.Support.Assert_Equal
           (Files.Text_Encoding.Searchable_Text ("ok " & Character'Val (16#E9#) & U8 ("é и ") & Character'Val (16#E2#)
              & Character'Val (16#80#)),
            U8 ("ok éé и "), "a three-byte character the cut split is dropped too");
         Files_Suite.Support.Assert_Equal
           (Files.Text_Encoding.Searchable_Text ("caf" & Character'Val (16#E9#), Complete => True), U8 ("café"),
            "a whole Windows-1252 file keeps its last byte, a character of its own");
      end;

      Reset_Root;
      Ada.Directories.Create_Path (Search_Root);
      Ada.Directories.Create_Path (Nested);
      Write_File (Join (Search_Root, "top-match.txt"), "alpha NEEDLE omega");
      Write_File (Join (Nested, "deep-match.txt"), "hidden needle inside");
      Write_File (Join (Search_Root, "plain.txt"), "nothing to see here");
      Write_Binary_File
        (Join (Search_Root, "binary.dat"), "needle" & Character'Val (0) & "needle");
      Big (Big'Last - 5 .. Big'Last) := "needle";

      Load := Files_Suite.Listings.Load_Directory (Search_Root, Settings);
      Files.Model.Initialize (Model, Search_Root, Load.Items, Root);
      --  As the window runs: each search through its helper.
      Files.Model.Jobs.Set_Background_Transfers (Model, True);

      --  Default scope is Filter_Here and the command is disabled without a query.
      Assert
        (Files.Model.Filtering.Search_Scope_Of (Model) = Files.UI_Types.Filter_Here,
         "a freshly loaded directory defaults to the Filter_Here scope");
      Assert
        (not Files.Commands.Status.Is_Enabled (Files.Commands.Search_Contents_Command, Model),
         "content search is disabled without filter text");

      Files.Model.Filtering.Set_Filter (Model, "needle");
      Assert
        (Files.Commands.Status.Is_Enabled (Files.Commands.Search_Contents_Command, Model),
         "content search is enabled once the filter has text");

      Routed :=
        Files.Controller.Execute_Non_Settings_Command (Files.Commands.Search_Contents_Command, Model, Settings);
      Routed.Operation := Complete_Operation (Model, Settings, Routed.Operation);
      Files_Suite.Support.Assert_Equal
        (Routed.Command,
         Files.Commands.Search_Contents_Command,
         "content search routes through the command registry");
      Files_Suite.Support.Assert_Equal
        (Routed.Operation.Status,
         Files.Operation_Results.Operation_Success,
         "content search command succeeds");
      Assert
        (Files.Model.Filtering.Search_Scope_Of (Model) = Files.UI_Types.Search_Contents,
         "running content search sets the Search_Contents scope");
      Assert (Files.Model.Filtering.Search_Results_Are_Active (Model), "content search shows search results");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Item_Count (Model),
         2,
         "content search returns only the two textual files whose contents match, "
         & "skipping binary and non-matching files");

      Files_Suite.Support.Assert_Equal

        (Files.Model.Visible_Count (Model),

         2,

         "content-search matches stay visible even when the filenames do not match the query");

      --  Search_Recursive_Command uses the Names scope on the same query.
      Routed :=
        Files.Controller.Execute_Non_Settings_Command (Files.Commands.Search_Recursive_Command, Model, Settings);
      Files_Suite.Support.Discard (Complete_Operation (Model, Settings, Routed.Operation));
      Assert
        (Files.Model.Filtering.Search_Scope_Of (Model) = Files.UI_Types.Search_Names,
         "recursive name search sets the Search_Names scope");

      --  Clearing the filter returns to Filter_Here and drops search-results state.
      Files_Suite.Support.Models.Run_Command (Files.Commands.Clear_Filter_Command, Model);
      Await_View (Model, Settings);
      Assert
        (Files.Model.Filtering.Search_Scope_Of (Model) = Files.UI_Types.Filter_Here,
         "clearing the filter returns to the Filter_Here scope");
      Assert
        (not Files.Model.Filtering.Search_Results_Are_Active (Model),
         "clearing the filter drops the search-results state");

      --  A byte cap cannot silently omit a match beyond the preview window.
      Write_File (Join (Search_Root, "oversize.txt"), Big);
      Files.Model.Filtering.Set_Filter (Model, "needle");
      Routed := Files.Controller.Execute_Non_Settings_Command (Files.Commands.Search_Contents_Command, Model, Settings);
      Routed.Operation := Complete_Operation (Model, Settings, Routed.Operation);
      Assert (Routed.Operation.Status = Files.Operation_Results.Operation_Success
              and then Files.Model.Last_Error_Key (Model) = "search.incomplete"
              and then Files.Model.Item_Count (Model) = 2,
              "content search shows its matches and notes an oversized file it could not search in full");

      --  But a match within what is read counts, however long the file is.
      Write_File (Join (Search_Root, "oversize.txt"), "needle" & Big);
      Routed := Files.Controller.Execute_Non_Settings_Command (Files.Commands.Search_Contents_Command, Model, Settings);
      Routed.Operation := Complete_Operation (Model, Settings, Routed.Operation);
      Files_Suite.Support.Assert_Equal
        (Routed.Operation.Status,
         Files.Operation_Results.Operation_Success,
         "an oversized file that matches within what is read does not fail the search");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Item_Count (Model), 3, "and it is listed with the other two matches");

      --  An empty query performs no search.
      Files.Model.Filtering.Set_Filter (Model, "");
      Routed :=
        Files.Controller.Execute_Non_Settings_Command (Files.Commands.Search_Contents_Command, Model, Settings);
      Files_Suite.Support.Assert_Equal
        (Routed.Operation.Status,
         Files.Operation_Results.Operation_Disabled,
         "an empty query performs no content search");
   end Test_Content_Search_Operation;
