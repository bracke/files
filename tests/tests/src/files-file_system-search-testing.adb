with Ada.Environment_Variables;
with Files.Text_Encoding;
with Files.Text_Case;
with Files.Text_Basics;

package body Files.File_System.Search.Testing is

   function Max_Search_Results return Natural is (Search.Max_Search_Results);

   Cap_Variable : constant String := "FILES_TEST_SEARCH_RESULT_CAP";

   procedure Cap_Results (Cap : Positive) is
   begin
      Test_Result_Cap := Cap;
      Ada.Environment_Variables.Set (Cap_Variable, Files.Text_Basics.Natural_Text (Cap));
   end Cap_Results;

   procedure Restore_Result_Cap is
   begin
      Test_Result_Cap := 0;
      Ada.Environment_Variables.Clear (Cap_Variable);
   end Restore_Result_Cap;

   procedure Install_From_Environment is
      Text : constant String := Ada.Environment_Variables.Value (Cap_Variable, "");
   begin
      if Text /= "" then
         Test_Result_Cap := Natural'Value (Text);
      end if;
   exception
      when Constraint_Error =>
         Test_Result_Cap := 0;
   end Install_From_Environment;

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
