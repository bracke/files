with Ada.Environment_Variables;
with Files.Filter_Terms.Contents;
with Files.Text_Encoding;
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
      return Boolean
   is
      Text  : constant String := Files.Text_Encoding.Searchable_Text (Bytes);
      State : Files.Filter_Terms.Contents.Scan :=
        Files.Filter_Terms.Contents.Start (Files.Filter_Terms.Parse (Query));
   begin
      if Query = "" or else Text = "" or else Files.Text_Encoding.Looks_Binary (Text) then
         return False;
      end if;
      Files.Filter_Terms.Contents.Add (State, Text);
      return Files.Filter_Terms.Contents.Matches (State);
   end Content_Matches;

   function Search_Names
     (Root_Path : String;
      Query     : String;
      Classes   : Files.File_Types.Classification;
      Options   : Files.Types.Listing_Options;
      Max_Items : Natural := Max_Search_Results)
      return Recursive_Search_Result is
     (Files.File_System.Search.Search_Names (Root_Path, Query, Classes, Options, Max_Items));

   function Search_Contents
     (Root_Path : String;
      Query     : String;
      Classes   : Files.File_Types.Classification;
      Options   : Files.Types.Listing_Options)
      return Recursive_Search_Result is
     (Files.File_System.Search.Search_Contents (Root_Path, Query, Classes, Options));

   function Search_Folder_With
     (Root_Path : String;
      Search    : not null access function return Recursive_Search_Result)
      return Folder_Search_Result renames Files.File_System.Search.Search_Folder_With;

end Files.File_System.Search.Testing;
