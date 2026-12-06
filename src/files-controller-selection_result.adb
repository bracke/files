separate (Files.Controller)
   function Selection_Result
     (Model      : in out Files.Model.Window_Model;
      Navigation : Files.Input_Actions.Grid_Navigation)
      return Controller_Result
   is
      Old_Index : constant Natural := Files.Model.Selection.Selected_Index (Model);
   begin
      case Navigation.Move is
         when Files.Input_Actions.Grid_Step =>
            Files.Model.Selection.Move (Model, Navigation.Direction);
         when Files.Input_Actions.Grid_First =>
            Files.Model.Selection.Select_First_Visible (Model);
         when Files.Input_Actions.Grid_Last =>
            Files.Model.Selection.Select_Last_Visible (Model);
         when Files.Input_Actions.Grid_Page_Up | Files.Input_Actions.Grid_Page_Down =>
            Files.Model.Selection.Move_By_Page
              (Model, Files.Model.Selection.Page_Rows (Model),
               Down => Navigation.Move = Files.Input_Actions.Grid_Page_Down);
         when Files.Input_Actions.No_Grid_Move =>
            null;
      end case;
      return Changed_Result (Old_Index, Files.Model.Selection.Selected_Index (Model), Controller_Selection_Moved);
   end Selection_Result;
