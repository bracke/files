separate (Files.Operations.History)
function Finish_Action
  (Model : in out Files.Model.Window_Model;
   Settings : Files.Settings.Settings_Model;
   Directory : String;
   Succeeded : Boolean) return Operation_Result
is
   Error_Key : constant String := (if Succeeded then "" else "error.undo.failed");
begin
   --  The action's status is said before a helper captures the model
   --  revision (moving the error after launch would make this action's
   --  reload stale) and kept whatever a reload done here finds.
   Reload_With_Error (Model, Settings, Error_Key);
   return Make_Result
     ((if Succeeded then Operation_Success else Operation_Failed), Error_Key, Directory);
end Finish_Action;
