with Files.UI_Types;
with Files.Model.Filtering;
with Files.Model.Jobs;
separate (Files.Operations)
function Refresh_If_Changed
  (Model    : in out Files.Model.Window_Model;
   Settings : Files.Settings.Settings_Model)
   return Operation_Result
is
begin
   if Files.Model.Jobs.Background_Transfers (Model) then
      return Files.Refresh.Start (Model, Settings);
   end if;
   --  A folder's change does not replace search results with its listing,
   --  as Files.Refresh.Start leaves them unless forced.
   if Files.Model.Filtering.Search_Results_Are_Active (Model) then
      return Make_Result (Operation_Success, Path => Files.Model.Current_Path (Model));
   end if;
   declare
      Root : constant String := Files.Model.Current_Path (Model);
      --  The folder is read only when it changed, its images' thumbnails
      --  deferred as every read in the window defers them.
      Read : constant Files.Refresh.View_Read :=
        Files.Refresh.Read_View
          (Root     => Root,
           Query    => "",
           Searched => Files.UI_Types.Filter_Here,
           Recent   => False,
           Settings => Settings,
           Previous => Files.Model.Directory_Signature_Of (Model),
           Folder   => Files.Refresh.Load_If_Changed_Deferring_Thumbnails,
           Force    => False);
   begin
      if not Read.Success then
         Files.Model.Set_Error (Model, To_String (Read.Error_Key));
         return Make_Result (Operation_Failed, To_String (Read.Error_Key), Root);
      elsif not Read.Reloaded then
         Files.Refresh.Settle_Unchanged (Model, Read.Signature, "", Settings.Show_Hidden_Files);
         return Make_Result (Operation_Success, Path => Root);
      end if;
      --  Shown as every view read again is: the complete selection kept
      --  where those items still are, missing thumbnails owed.
      Files.Refresh.Reinstall_Listing
        (Model, Read.Items, Read.Signature,
         Keep_Selection => True,
         Owe_Thumbnails => True,
         Show_Hidden    => Settings.Show_Hidden_Files);
      return Make_Result (Operation_Success, Path => Root);
   end;
end Refresh_If_Changed;
