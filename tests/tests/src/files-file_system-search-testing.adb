with Files.Text_Case;

package body Files.File_System.Search.Testing is

   function Content_Matches
     (Bytes : String;
      Query : String)
      return Boolean is
     (Files.File_System.Search.Folded_Content_Matches (Bytes, Files.Text_Case.Fold_Case (Query)));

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

end Files.File_System.Search.Testing;
