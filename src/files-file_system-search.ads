with Files.UI_Types;

--  Recursive name and content search below a folder. Clients with this,
--  not the whole of Files.File_System.
package Files.File_System.Search is

   --  A search's answer. Success with Items is an answer to show, partial
   --  or not; only a root that could not be searched at all fails.
   type Recursive_Search_Result is record
      Success   : Boolean := False;
      Items     : Item_Vectors.Vector;
      Error_Key : UString;
      --  There are more matches than a search keeps: Items are the first
      --  found, and the walk ended there.
      Truncated : Boolean := False;
      --  Something under the root could not be searched (a folder or file
      --  that could not be read, one past Max_Search_Depth, a text file
      --  longer than is read with no match in what was): a match there is
      --  missing from Items.
      Incomplete : Boolean := False;
      --  How many files and folders were looked at, matches or not.
      Looked_At  : Natural := 0;
   end record;

   --  Whether Key is one of the notices a search's answer is shown with
   --  ("search.truncated", "search.incomplete", "search.no_matches",
   --  "search.stopped"): a notice about the results shown,
   --  not an operation's diagnostic, so it does not outlive them.
   --
   --  @param Key An error line's key.
   --  @return True for a search notice.
   function Is_Notice (Key : String) return Boolean is
     (Key in "search.truncated" | "search.incomplete" | "search.no_matches" | "search.stopped");

   --  A folder searched to show its results: the answer, the notice it is
   --  shown with and the folder's signature as the search found it (taken
   --  before the walk, so a change made while it ran leaves them stale).
   type Folder_Search_Result is record
      Success   : Boolean := False;
      Items     : Item_Vectors.Vector;
      Error_Key : UString;
      Notice    : UString;
      Signature : Directory_Signature;
      --  How many files and folders the search looked at.
      Looked_At : Natural := 0;
   end record;

   --  The one search a view's results come from, in the window or in a
   --  helper: Search_Names or Search_Contents by Scope, or the duplicates where
   --  Query asks for them (is:duplicate), its Notice_Of, and
   --  Directory_State of Root_Path as the search began (Search_Folder_With).
   --
   --  @param Root_Path Directory where the search starts.
   --  @param Query What to search for.
   --  @param Scope By name or by content.
   --  @param Classes Filetype and icon maps items are classified by.
   --  @param Options Hidden-entry and sort policy.
   --  @param Labelled Whether an item's path has the label and the note the
   --    query asks for; without it such a query finds nothing.
   --  @param Report Told what is found so far, as the search goes on: before
   --    each item it looks at, and at each page it reads.
   --  @return The results with their notice and signature, or why the
   --    search failed.
   function Search_Folder
     (Root_Path : String;
      Query     : String;
      Scope     : Files.UI_Types.Tree_Search_Scope;
      Classes   : Files.File_Types.Classification;
      Options   : Files.Types.Listing_Options;
      Labelled  : access function (Path : String) return Boolean := null;
      Report    : access procedure (Found : Item_Vectors.Vector) := null)
      return Folder_Search_Result;

private

   --  How many matches either search returns; one more found makes the
   --  answer Truncated.
   Default_Max_Search_Results : constant := 10_000;

   --  Test seam: a lower cap the suite sets (Search.Testing.Cap_Results, or
   --  FILES_TEST_SEARCH_RESULT_CAP in a helper it starts), so a test reaches
   --  the cap without writing ten thousand files; 0 is none.
   Test_Result_Cap : Natural := 0;
   pragma Atomic (Test_Result_Cap);

   --  @return How many matches either search returns: Default_Max_Search_Results
   --    unless the suite lowered it.
   function Max_Search_Results return Natural is
     (if Test_Result_Cap = 0 then Default_Max_Search_Results else Test_Result_Cap);

   --  How deep either search walks below its root; a folder past it goes
   --  unsearched and makes the answer Incomplete.
   Max_Search_Depth : constant := 64;

   --  The notice a search's answer is shown with: "search.truncated" when it
   --  found more than it keeps, "search.incomplete" when something went
   --  unsearched, "search.no_matches" when it found nothing, else "".
   --
   --  @param Found A successful search's answer.
   --  @return The notice key, or "".
   function Notice_Of (Found : Recursive_Search_Result) return String is
     (if Found.Truncated then "search.truncated"
      elsif Found.Incomplete then "search.incomplete"
      elsif Found.Items.Is_Empty then "search.no_matches"
      else "");

   --  A folder's search shown as its results: Root_Path's Directory_State
   --  taken first, then Search run, so an entry the root gains while the
   --  walk runs makes the results' signature stale (Refresh_If_Changed reads
   --  them again) rather than counted as though they held it.
   --
   --  @param Root_Path Directory where the search starts.
   --  @param Search The walk, by name or by content.
   --  @return The results with their notice and signature, or why the
   --    search failed.
   function Search_Folder_With
     (Root_Path : String;
      Search    : not null access function return Recursive_Search_Result)
      return Folder_Search_Result;

   --  Search a directory tree recursively for item names matching Query.
   --  A folder below the root that cannot be read is skipped (Incomplete),
   --  and a match past Max_Items ends the walk (Truncated); both keep what
   --  was found.
   --  A match inside a hidden folder below the root is itself Hidden, as a
   --  search with hidden files hidden never reaches it (so results can hide
   --  it in place when the setting does).
   --
   --  @param Root_Path Directory where recursive search starts.
   --  @param Query What to look for (Files.Filter_Terms), in names; its in:
   --    folder is searched in place of Root_Path.
   --  @param Classes Filetype and icon maps items are classified by
   --    (Files.Settings.Classification_Of the settings).
   --  @param Options Hidden-entry and sort policy (Files.Settings.Listing_Options_Of).
   --  @param Max_Items Maximum number of matching items to return.
   --  @param Labelled As Search_Folder's.
   --  @param Report As Search_Folder's.
   --  @return Deterministic recursive search result or recoverable error.
   function Search_Names
     (Root_Path : String;
      Query     : String;
      Classes   : Files.File_Types.Classification;
      Options   : Files.Types.Listing_Options;
      Max_Items : Natural := Max_Search_Results;
      Labelled  : access function (Path : String) return Boolean := null;
      Report    : access procedure (Found : Item_Vectors.Vector) := null)
      return Recursive_Search_Result;

   --  Search a directory tree for text files and PDFs that contain every
   --  word of Query, ignoring case, with Search_Names's walk: real folders
   --  only (a linked folder is an item, so cycles are impossible),
   --  Max_Search_Depth deep, and cancellable. Each match says where it was
   --  found (Directory_Item.Found). A text file is read whole, up to 1 GiB,
   --  a PDF page by page. Past Max_Search_Results matches the answer is
   --  Truncated; a file it could not read, or not to its end, without a match
   --  in what it read, makes it Incomplete.
   --
   --  @param Root_Path Directory where the search starts.
   --  @param Query What to look for (Files.Filter_Terms); without words but
   --    those for the name, no file is read.
   --  @param Classes Filetype and icon maps items are classified by
   --    (Files.Settings.Classification_Of the settings).
   --  @param Options Hidden-entry and sort policy (Files.Settings.Listing_Options_Of).
   --  @param Labelled As Search_Folder's.
   --  @param Report As Search_Folder's.
   --  @return The matching files, or why the search failed.
   function Search_Contents
     (Root_Path : String;
      Query     : String;
      Classes   : Files.File_Types.Classification;
      Options   : Files.Types.Listing_Options;
      Labelled  : access function (Path : String) return Boolean := null;
      Report    : access procedure (Found : Item_Vectors.Vector) := null)
      return Recursive_Search_Result;

end Files.File_System.Search;
