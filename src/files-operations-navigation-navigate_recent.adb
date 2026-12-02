separate (Files.Operations.Navigation)
function Navigate_Recent
  (Model    : in out Files.Model.Window_Model;
   Settings : Files.Settings.Settings_Model)
   return Operation_Result
is
begin
   --  Already shown, the view is listed again in place (keeping the place
   --  in it), not entered a second time.
   if Files.Model.Recent.In_Recent_View (Model) then
      return Files.Operations.Support.Reload_Current_Directory (Model, Settings, Preserve_Selection => True);
   end if;
   --  Read and entered as every view read is shown: the Recent view has no
   --  folder, so no signature to compare with.
   declare
      Read : constant Files.Refresh.View_Read :=
        Files.Refresh.Read_View
          (Root     => "",
           Query    => "",
           Searched => Files.UI_Types.Filter_Here,
           Recent   => True,
           Settings => Settings,
           Previous => Files.File_System_Types.Unknown_Signature (""),
           Folder   => Files.Refresh.Load_Deferring_Thumbnails);
   begin
      Files.Refresh.Reinstall_Listing
        (Model, Read.Items, Read.Signature,
         Recent         => True,
         Keep_Selection => False,
         Show_Hidden    => Settings.Show_Hidden_Files);
   end;
   return Make_Result (Operation_Navigated);
end Navigate_Recent;
