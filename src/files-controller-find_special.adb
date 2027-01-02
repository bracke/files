with Files.Controller.Operation_Commands;
with Files.Filter_Terms;
with Files.Model.Filtering;
with Files.Model.Search_Bar;
with Files.Operation_Results;
with Files.UI_Types;
separate (Files.Controller)
   function Find_Special
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Command  : Files.Commands.Command_Id)
      return Controller_Result
   is
      Duplicates : constant Boolean := Command in Files.Commands.Find_Duplicates_Command;
      Operation  : Files.Operation_Results.Operation_Result;
   begin
      if Files.Model.Filtering.Search_Results_Are_Active (Model) then
         Files.Model.Filtering.Clear_Search_Results (Model);
      end if;
      if Duplicates then
         Files.Model.Borrow_Sort (Model, Files.Types.Sort_Size, Ascending => False);
      end if;
      Files.Model.Filtering.Set_Filter
        (Model,
         (if Duplicates then Files.Filter_Terms.Duplicates_Term
          elsif Command in Files.Commands.Find_Broken_Links_Command then Files.Filter_Terms.Broken_Term
          else Files.Filter_Terms.Empty_Term));
      Files.Model.Filtering.Choose
        (Model, (Place => Files.Filter_Terms.Subfolders, In_Contents => Duplicates, others => <>));
      Files.Model.Search_Bar.Show (Model);
      Operation := Operation_Commands.Run_Search
        (Model, Settings, (if Duplicates then Files.UI_Types.Search_Contents else Files.UI_Types.Search_Names));
      return Make_Result (Controller_Command_Executed, Command, Operation);
   end Find_Special;
