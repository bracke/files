separate (Files.Controller.Handle_Key)
--  While a foreground job (a long paste or an operation) runs, its progress
--  overlay owns the keyboard: the close key (Escape unless rebound) requests
--  cancellation (what is done is kept), Space has it wait or go on, the paste
--  key adds what is to be pasted after it, and every other key is swallowed so
--  no command runs behind the modal-lite panel.
procedure Foreground_Job_Key (Handled : out Boolean; Result : out Controller_Result) is
begin
   Handled := True;
   Result := Make_Result (Controller_Ignored);
   if Key = Guikit.Input.Key_Space and then Modifiers = Guikit.Input.No_Modifiers then
      Result := Toggle_Foreground_Job_Pause (Model);
   elsif Action.Kind = Files.Input_Actions.Command_Input_Action
     and then Files.Commands."=" (Action.Command, Files.Commands.Paste_Items_Command)
   then
      --  Runs as the command does; Begin_Paste_To has it wait.
      Handled := False;
   elsif Is_Close_Key then
      --  As the panel's Cancel button does.
      Result := Handle_Foreground_Job_Cancel (Model, Settings);
   end if;
end Foreground_Job_Key;
