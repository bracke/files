separate (Files.Operations.Opening)
function Unsafe_Open_Action
  (Model : in out Files.Model.Window_Model;
   Path  : String)
   return Operation_Result is
begin
   return Failed (Model, "error.open_action.unsafe_placeholder", Path);
end Unsafe_Open_Action;
