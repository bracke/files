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
   --  The other thing that ends by time: the bar's "Opening ...".
   Files.Controller.Expire_Launch_Notice (Runtime.Model);
end Handle_Type_Ahead_Timeout;
