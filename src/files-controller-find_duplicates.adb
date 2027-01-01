with Files.Controller.Operation_Commands;
with Files.Filter_Terms;
with Files.Model.Filtering;
with Files.Model.Search_Bar;
with Files.Operation_Results;
with Files.UI_Types;
separate (Files.Controller)
   function Find_Duplicates
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Controller_Result
   is
      Operation : Files.Operation_Results.Operation_Result;
   begin
      if Files.Model.Filtering.Search_Results_Are_Active (Model) then
         Files.Model.Filtering.Clear_Search_Results (Model);
      end if;
      Files.Model.Borrow_Sort (Model, Files.Types.Sort_Size, Ascending => False);
      Files.Model.Filtering.Set_Filter (Model, Files.Filter_Terms.Duplicates_Term);
      Files.Model.Filtering.Choose
        (Model, (Place => Files.Filter_Terms.Subfolders, In_Contents => True, others => <>));
      Files.Model.Search_Bar.Show (Model);
      Operation := Operation_Commands.Run_Search (Model, Settings, Files.UI_Types.Search_Contents);
      return Make_Result (Controller_Command_Executed, Files.Commands.Find_Duplicates_Command, Operation);
   end Find_Duplicates;
