--  What the suite reaches of Files.File_System.Search that is not part of its interface.
package Files.File_System.Search.Testing is

   --  @return How many matches either search returns (Max_Search_Results).
   function Max_Search_Results return Natural;

   --  Lower how many matches either search returns, in this process and in
   --  the helpers it starts (through FILES_TEST_SEARCH_RESULT_CAP), until
   --  Restore_Result_Cap.
   --
   --  @param Cap The matches a search keeps; one more makes it Truncated.
   procedure Cap_Results (Cap : Positive);

   --  Searches keep Default_Max_Search_Results again, here and in the
   --  helpers started from now on.
   procedure Restore_Result_Cap;

   --  Take the cap FILES_TEST_SEARCH_RESULT_CAP names, for a helper the
   --  suite started.
   procedure Install_From_Environment;

   --  Whether Bytes, text and not binary, contain Query, ignoring case.
   --  UTF-16 and Windows-1252 text is searched as what it says
   --  (Files.Text_Encoding.Searchable_Text).
   --
   --  @param Bytes A file's first bytes.
   --  @param Query Text to look for; "" matches nothing.
   --  @return True for a text match.
   function Content_Matches
     (Bytes : String;
      Query : String)
      return Boolean;

   --  Search a directory tree recursively for item names matching Query.
   --
   --  @param Root_Path Directory where recursive search starts.
   --  @param Query Case-insensitive name fragment to match.
   --  @param Classes Filetype and icon maps.
   --  @param Options Hidden-entry and sort policy.
   --  @param Max_Items Maximum number of matching items to return.
   --  @return Deterministic recursive search result or recoverable error.
   function Search_Names
     (Root_Path : String;
      Query     : String;
      Classes   : Files.File_Types.Classification;
      Options   : Files.Types.Listing_Options;
      Max_Items : Natural := Max_Search_Results)
      return Recursive_Search_Result;

   --  Search a directory tree for text files whose first bytes contain Query.
   --
   --  @param Root_Path Directory where the search starts.
   --  @param Query Text to look for.
   --  @param Classes Filetype and icon maps.
   --  @param Options Hidden-entry and sort policy.
   --  @return The matching files, or why the search failed.
   function Search_Contents
     (Root_Path : String;
      Query     : String;
      Classes   : Files.File_Types.Classification;
      Options   : Files.Types.Listing_Options)
      return Recursive_Search_Result;

   --  A folder's search shown as its results, the root's signature taken
   --  before Search runs (Files.File_System.Search.Search_Folder_With).
   --
   --  @param Root_Path Directory where the search starts.
   --  @param Search The walk.
   --  @return The results with their notice and signature.
   function Search_Folder_With
     (Root_Path : String;
      Search    : not null access function return Recursive_Search_Result)
      return Folder_Search_Result;

end Files.File_System.Search.Testing;
