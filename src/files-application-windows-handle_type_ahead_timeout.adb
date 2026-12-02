separate (Files.Application.Windows)
procedure Handle_Type_Ahead_Timeout
  (Runtime : in out Runtime_Window) is
begin
   if Files.Application.Window_Policy.Type_Ahead_Expired
     (Pending  => Files.Model.Selection.Type_Ahead_Buffer (Runtime.Model) /= "",
      Now      => Ada.Real_Time.Clock,
      Typed_At => Runtime.Type_Ahead_Input_At)
   then
      Files.Controller.Expire_Type_Ahead (Runtime.Model);
   end if;
end Handle_Type_Ahead_Timeout;
