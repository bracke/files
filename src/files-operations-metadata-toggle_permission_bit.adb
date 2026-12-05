with Files.Items;
separate (Files.Operations.Metadata)
function Toggle_Permission_Bit
  (Model    : in out Files.Model.Window_Model;
   Bit      : Natural;
   Settings : Files.Settings.Settings_Model)
   return Operation_Result
is
begin
   if Bit > 8 then
      return Disabled (Model, "error.permissions.failed");
   end if;
   declare
      Refusal : constant Operation_Result := Metadata_Refusal (Model, Permissions_Metadata);
   begin
      if Refusal.Status /= Operation_Success then
         return Refusal;
      end if;
   end;

   declare
      Item     : constant Files.Items.Directory_Item := Files.Model.Selection.Selected_Item (Model);
      Available : Boolean;
      Mode : constant Natural :=
        Files.File_System.Permissions.Permission_Bits_Of (To_String (Item.Full_Path), Available);
      Mask     : constant Natural := 2 ** (8 - Bit);
      New_Mode : constant Natural :=
        (if (Mode / Mask) mod 2 = 1
         then Mode - Mask
         else Mode + Mask);
   begin
      if not Available then
         return Failed (Model, "error.permissions.failed", To_String (Item.Full_Path));
      end if;
      return Set_Permissions_For (Model, New_Mode, Settings);
   end;
end Toggle_Permission_Bit;
