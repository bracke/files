separate (Files.Application.Windows)
procedure Handle_Type_Ahead_Timeout
  (Runtime : in out Runtime_Window) is
begin
   if Files.Model.Selection.Type_Ahead_Buffer (Runtime.Model) /= ""
     and then Ada.Real_Time.Clock > Runtime.Type_Ahead_Input_At + Type_Ahead_Timeout
   then
      Files.Controller.Expire_Type_Ahead (Runtime.Model);
   end if;
end Handle_Type_Ahead_Timeout;
