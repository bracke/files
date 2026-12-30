with Files.Model.Filtering;
with Files.UI_Types;
with Files.Operation_Results;
with Files.Controller.Operation_Commands;
separate (Files.Controller)
   function Choose_Search
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Choice   : Files.Filter_Terms.Choices)
      return Controller_Result
   is
      use type Files.Filter_Terms.Choices;
      Had_Results : constant Boolean := Files.Model.Filtering.Search_Results_Are_Active (Model);
      Operation   : Files.Operation_Results.Operation_Result := Empty_Operation;
   begin
      if Choice = Files.Model.Filtering.Choices_Of (Model) then
         return Make_Result (Controller_Text_Updated);
      end if;
      Files.Model.Set_Error (Model, "");
      Files.Model.Filtering.Choose (Model, Choice);
      Operation.Status := Files.Operation_Results.Operation_Success;
      if Files.Model.Filtering.Search_Scope_Of (Model) in Files.UI_Types.Tree_Search_Scope
        and then not Files.Model.Filtering.Asks_Nothing (Model)
      then
         Operation :=
           Operation_Commands.Run_Search (Model, Settings, Files.Model.Filtering.Search_Scope_Of (Model));
      elsif Had_Results then
         --  End the results before the folder is read again: that moves the
         --  listing revision, so a read started before it would be stale. It
         --  takes the place searched back too, which is then chosen again.
         Files.Model.Filtering.Clear_Search_Results (Model);
         Files.Model.Filtering.Choose (Model, Choice);
         Operation := Files.Operations.Refresh (Model, Settings);
      end if;
      return Make_Result (Controller_Command_Executed, Files.Commands.Focus_Filter_Input_Command, Operation);
   end Choose_Search;
