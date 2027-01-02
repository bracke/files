with Files.Model.Filtering;
separate (Files.Job_Drivers.Operation.Advance)
function Choose return Disposition is
   use type Files.UI_Types.Search_Scope;
   Succeeded : constant Boolean :=
     not Cancelled and then Done.Result.Status = Files.Operation_Results.Operation_Success;
begin
   if Done.Kind in Trash | Delete_Permanently | Erase | Restore | Empty_Trash | Undo | Redo
     and then Succeeded and then not History_Lost
     and then Done.Searched /= Files.UI_Types.Filter_Here
     --  The helper's model searched again after acting (a search sets the
     --  signature it read; a helper's model starts with none).
     and then Done.Signature.Taken
     and then Matches_Current_Context (Work)
     and then Files.Model.Filtering.Search_Results_Are_Active (Model)
     and then Files.Model.Filtering.Search_Scope_Of (Model) = Done.Searched
     and then Files.Model.Filtering.Search_Query (Model) = To_String (Work.Query)
   then
      --  Its results are the view after the operation: shown as they are,
      --  not searched for a second time. Otherwise (it failed, its history
      --  was given up and its work is recovered, or the window's view
      --  moved on) the view is read again below: then nothing the helper
      --  read is the view any more.
      return Apply_Snapshot;
   elsif Done.Kind in Trash | Delete_Permanently | Erase | Restore | Empty_Trash | Undo | Redo
     or else (Done.Kind in Duplicate | Compressing | Extract | Add_To_Archive
                 | Generate_Thumbnails | New_From_Template | Changes_In_Place | Picture_Copies | Join_PDFs
                 | Take_Pages | Set_Sound_Detail
              and then not Succeeded)
   then
      return Reload_View;
   elsif Succeeded and then Work.Leave_Results and then Same_View then
      --  The helper read nothing again: the window does, and selects what
      --  was made.
      return Owe_Reload;
   elsif Succeeded and then Matches_Current_Context (Work) then
      return Apply_Snapshot;
   elsif not Same_View then
      return Leave_View;
   elsif Succeeded then
      return Owe_Reload;
   else
      return Report;
   end if;
end Choose;
