with Files.File_System.Search;
with Files.Model.Filtering;
with Files.Refresh;
separate (Files.Operations.Navigation)
function Run_Search
  (Model    : in out Files.Model.Window_Model;
   Settings : Files.Settings.Settings_Model;
   Scope    : Files.UI_Types.Tree_Search_Scope)
   return Operation_Result
is
   Root : constant String := Files.Model.Current_Path (Model);
begin
   declare
      Refusal : constant Operation_Result := Search_Refusal (Model);
   begin
      if Refusal.Status /= Operation_Success then
         return Refusal;
      end if;
   end;
   declare
      --  The recursive search below the current folder for the filter text.
      Query : constant String := Files.Model.Filtering.Filter_Text (Model);
      Found : constant Files.File_System.Search.Folder_Search_Result :=
        Files.File_System.Search.Search_Folder
          (Root, Query, Scope,
           Files.Settings.Classification_Of (Settings), Files.Settings.Listing_Options_Of (Settings));
   begin
      if not Found.Success then
         Files.Model.Set_Error (Model, To_String (Found.Error_Key));
         return Make_Result (Operation_Failed, To_String (Found.Error_Key), Root);
      end if;
      --  New results are the view now, a listing owed to the folder
      --  settled; a partial answer is still shown, with a notice that it is
      --  one: a limit cut it short, or something under the root went
      --  unsearched.
      Files.Refresh.Reinstall_Listing
        (Model, Found.Items, Found.Signature,
         Searched    => Scope,
         Query       => Query,
         New_Results => True,
         Show_Hidden => Settings.Show_Hidden_Files,
         Error_Line  => To_String (Found.Notice));
      return Make_Result (Operation_Success, Path => Root);
   end;
exception
   when Swallowed : others =>
      Files.Diagnostics.Note (Swallowed, "Files.Operations");
      Files.Model.Set_Error (Model, "error.search.failed");
      return Make_Result (Operation_Failed, "error.search.failed", Root);
end Run_Search;
