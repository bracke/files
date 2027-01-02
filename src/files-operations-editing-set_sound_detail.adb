with Files.File_System.Sound_Tags;
with Files.Operations.Replacing;
separate (Files.Operations.Editing)
function Set_Sound_Detail
  (Model    : in out Files.Model.Window_Model;
   Settings : Files.Settings.Settings_Model;
   Field    : Files.Media_Facts.Sound_Field;
   Value    : String)
   return Operation_Result
is
   Failed_Key : constant String := "error.tags.failed";
   Refusal    : constant Operation_Result := Selection_Refusal (Model);
begin
   if Refusal.Status /= Operation_Success then
      return Refusal;
   end if;
   declare
      Song   : constant String :=
        Files.IO.Fs_Primitives.Real_Name (To_String (Files.Model.Selection.Selected_Item (Model).Full_Path));
      Before : constant String := Files.File_Identities.Revision (Song);
      Stage  : constant String := Files.Jobs.Context.Create_Stage (Files.IO.Fs_Primitives.Parent_Directory (Song));
      Staged : constant String := Hostkit.Fs.Join (Stage, Files.Name_Parts.Leaf_Of (Song));
      Undo   : Undo_Outcome := Undo_Covered;
      Done   : Files.File_System.Mutation_Result :=
        Files.File_System.Sound_Tags.Write_Changed (Song, Staged, Field, Value);
   begin
      if Done.Success
        and then (Files.Jobs.Context.Cancelled
                  --  Changed by someone else while it was read.
                  or else Before = "" or else Files.File_Identities.Revision (Song) /= Before)
      then
         Done := (Success => False, Error_Key => To_Unbounded_String (Failed_Key));
      end if;
      if Done.Success then
         Done := Files.Operations.Replacing.Put_In_Place (Model, Staged, Song, Undo);
      end if;
      Discard_Stage (Stage);
      if not Done.Success then
         Reload_With_Error (Model, Settings, To_String (Done.Error_Key), Song, Notice_Key => Undo_Notice (Undo));
         return Make_Result (Operation_Failed, To_String (Done.Error_Key), Song);
      end if;
      return Reload_Saying (Model, Settings, Undo_Notice (Undo), Select_Path => Song);
   end;
end Set_Sound_Detail;
