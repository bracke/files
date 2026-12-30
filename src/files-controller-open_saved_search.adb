with Files.Controller.Operation_Commands;
with Files.Model.Filtering;
with Files.Model.Search_Bar;
with Files.Operation_Results;
with Files.Operations.Navigation;
with Files.Settings.Saved_Searches;
with Files.UI_Types;
separate (Files.Controller)
   function Open_Saved_Search
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Name     : String)
      return Controller_Result
   is
      Index     : constant Natural := Files.Settings.Saved_Searches.Index_Of (Settings, Name);
      Operation : Files.Operation_Results.Operation_Result;
   begin
      if Index = 0 then
         return Make_Result (Controller_Ignored);
      end if;
      declare
         Item : constant Files.Settings.Saved_Search := Settings.Searches (Index);
      begin
         Operation := Files.Operations.Navigation.Select_Root (Model, Settings, To_String (Item.Folder));
         if Operation.Status = Files.Operation_Results.Operation_Failed then
            Files.Model.Set_Error (Model, "error.search.folder", To_String (Item.Folder));
            Operation.Error_Key := To_Unbounded_String ("error.search.folder");
            return Make_Result (Controller_Command_Executed, Files.Commands.Open_Saved_Search_Command, Operation);
         elsif Operation.Status = Files.Operation_Results.Operation_Disabled then
            return Make_Result (Controller_Ignored);
         end if;
         if Files.Model.Filtering.Search_Results_Are_Active (Model) then
            Files.Model.Filtering.Clear_Search_Results (Model);
         end if;
         Files.Model.Return_Sort (Model);
         if Item.Sorted then
            Files.Model.Borrow_Sort (Model, Item.Sort, Item.Ascending);
         end if;
         Files.Model.Filtering.Set_Filter (Model, To_String (Item.Words));
         Files.Model.Filtering.Choose (Model, Item.Choice);
         Files.Model.Search_Bar.Show (Model);
         if Files.Model.Filtering.Search_Scope_Of (Model) in Files.UI_Types.Tree_Search_Scope
           and then not Files.Model.Filtering.Asks_Nothing (Model)
         then
            Operation :=
              Operation_Commands.Run_Search (Model, Settings, Files.Model.Filtering.Search_Scope_Of (Model));
         end if;
      end;
      return Make_Result (Controller_Command_Executed, Files.Commands.Open_Saved_Search_Command, Operation);
   end Open_Saved_Search;
