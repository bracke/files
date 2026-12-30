separate (Files.Refresh.Advance)
--  A new search's step: what it has found since is added, and once it has
--  looked everywhere the results end as every view shown does.
function Advance_Search return Boolean is
   Before : constant Natural := Files.Model.Filtering.Batches_Added (Model);
begin
   if Files.Model.Command_Palette.Is_Open (Model)
     or else Files.Model.Rename.Is_Active (Model)
     or else Files.Model.Creation.Temporary_Item_Is_Active (Model)
   then
      --  Rows moving would take the edit away: they wait.
      return False;
   end if;
   --  Asked first: what a finished helper published is all there.
   Files.Jobs.Process.Poll (Job, Finished, Cancelled);
   Take_Batches (Model, Job);
   if not Finished then
      return Files.Model.Filtering.Batches_Added (Model) /= Before;
   end if;
   if Cancelled then
      Stop_Search (Model);
      return True;
   end if;
   Done := Read_Outcome (Files.Jobs.Process.Path (Job, Files.Jobs.Process.Result_File));
   Files.Model.Filtering.Add_Found (Model, Done.Items);
   Cancel (Model);
   if Done.Success then
      Files.Model.Filtering.Note_Looked_At (Model, Done.Looked_At);
      Settle_Unchanged (Model, Done.Signature, To_String (Done.Notice), Settings.Show_Hidden_Files);
   else
      Note_Failed;
      Files.Model.Filtering.Note_Search_Stopped (Model);
      Files.Model.Set_Error (Model, To_String (Done.Error_Key));
      if Files.Model.Item_Count (Model) = 0 then
         --  Nothing could be searched: the folder is shown again.
         declare
            Listing : constant Files.Operation_Results.Operation_Result := Start (Model, Settings, Force => True);
            pragma Unreferenced (Listing);
         begin
            null;
         end;
      end if;
   end if;
   return True;
exception
   when Swallowed : others =>
      --  What was found stays.
      Files.Diagnostics.Note (Swallowed, "Files.Refresh");
      Note_Failed;
      Cancel (Model);
      Files.Model.Filtering.Note_Search_Stopped (Model);
      Files.Model.Set_Error (Model, "error.search.failed");
      return True;
end Advance_Search;
