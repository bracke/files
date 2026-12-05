with Files.Items;
separate (Files.Operations.Metadata)
function Set_Permissions_For
  (Model    : in out Files.Model.Window_Model;
   New_Mode : Natural;
   Settings : Files.Settings.Settings_Model)
   return Operation_Result
is
begin
   declare
      Refusal : constant Operation_Result := Metadata_Refusal (Model, Permissions_Metadata);
   begin
      if Refusal.Status /= Operation_Success then
         return Refusal;
      end if;
   end;

   declare
      Item      : constant Files.Items.Directory_Item := Files.Model.Selection.Selected_Item (Model);
      Path      : constant String :=
        Files.IO.Fs_Primitives.Full_Name (To_String (Item.Full_Path));
      Old_Mode : Natural;
      Identity : Files.Types.UString;
      --  Where the mode is not the whole of an entry's access (a Windows
      --  DACL), the record before and after is kept too, so undo and redo
      --  put back exactly what was there rather than re-derive it.
      Old_Access, New_Access : Files.Types.UString;
      Mutation  : constant Files.File_System.Mutation_Result :=
        Files.File_System.Permissions.Change_Access
          (Path, "", New_Mode, "", Old_Mode, Old_Access, New_Access, Identity);
   begin
      if not Mutation.Success then
         return Failed (Model, To_String (Mutation.Error_Key), Path);
      end if;

      return Finish_Attribute_Change
        (Model, Settings, Files.Undo.History.Undo_Set_Permissions, Path, Identity,
         Old_Text => Files.Undo.Payloads.Mode_Text (Old_Mode, To_String (Old_Access)),
         New_Text => Files.Undo.Payloads.Mode_Text (New_Mode, To_String (New_Access)));
   end;
end Set_Permissions_For;
