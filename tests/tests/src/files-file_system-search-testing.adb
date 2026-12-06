with Files.Text_Encoding;
with Files.Text_Case;

package body Files.File_System.Search.Testing is

   function Max_Search_Results return Natural is (Search.Max_Search_Results);

   function Content_Matches
     (Bytes : String;
      Query : String)
      return Boolean is
     (Files.Text_Encoding.Text_Contains
        (Files.Text_Encoding.Searchable_Text (Bytes), Files.Text_Case.Fold_Case (Query)));

   function Search_Names
     (Root_Path : String;
      Query     : String;
      Classes   : Files.File_Types.Classification;
      Options   : Files.Types.Listing_Options;
      Max_Items : Natural := Max_Search_Results)
      return Recursive_Search_Result renames Files.File_System.Search.Search_Names;

   function Search_Contents
     (Root_Path : String;
      Query     : String;
      Classes   : Files.File_Types.Classification;
      Options   : Files.Types.Listing_Options)
      return Recursive_Search_Result renames Files.File_System.Search.Search_Contents;

   function Search_Folder_With
     (Root_Path : String;
      Search    : not null access function return Recursive_Search_Result)
      return Folder_Search_Result renames Files.File_System.Search.Search_Folder_With;

end Files.File_System.Search.Testing;
