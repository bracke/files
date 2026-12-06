separate (Files.Controller)
   function Confirm_Tree_Pick
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Controller_Result
   is
      Mode : constant Files.Model.Tree_Pick_Mode := Files.Model.Tree_Panel.Pick_Mode_Of (Model);
   begin
      --  An empty target can occur while a newly seeded tree has no visible
      --  rows: the picker stays open rather than turning Choose into Cancel.
      if not Files.Model.Tree_Panel.Pick_Is_Active (Model)
        or else Mode = Files.Model.Pick_None
        or else Files.Model.Tree_Panel.Pick_Target (Model) = ""
      then
         return Make_Result (Controller_Ignored);
      end if;
      declare
         Command : constant Files.Commands.Command_Id :=
           (if Mode = Files.Model.Pick_Move then Files.Commands.Move_To_Command else Files.Commands.Copy_To_Command);
         Op      : constant Files.Operation_Results.Operation_Result :=
           Files.Operations.Paste.Begin_Paste_To
             (Model, Settings, Files.Model.Tree_Panel.Pick_Sources (Model),
              Files.Model.Tree_Panel.Pick_Target (Model),
              (if Mode = Files.Model.Pick_Move
                then Files.File_System_Types.Drop_Move
                else Files.File_System_Types.Drop_Copy));
      begin
         if Op.Status /= Files.Operation_Results.Operation_Success then
            return Make_Result (Controller_Ignored, Command, Op);
         end if;
         Files.Model.Tree_Panel.End_Pick (Model);
         return Make_Result (Controller_Command_Executed, Command, Op);
      end;
   end Confirm_Tree_Pick;
