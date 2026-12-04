with Files.Settings.Open_Actions;
separate (Files.Operations.Opening)
procedure Prepare_Open_Actions
  (Model     : in out Files.Model.Window_Model;
   Settings  : Files.Settings.Settings_Model;
   Modifiers : Guikit.Input.Modifier_Set;
   Actions   : out Files.Desktop_Applications.Open_Action_Vectors.Vector;
   Paths     : out Files.Types.String_Vectors.Vector;
   Result    : out Operation_Result)
is
   Items : constant Files.Items.Item_Vectors.Vector := Files.Model.Selection.Selected_Items (Model);

   --  The open action for Item's type, its placeholders expanded, or the
   --  refusal: no action for the type, or one using a placeholder unsafely.
   function Item_Open_Action
     (Item   : Files.Items.Directory_Item;
      Action : out Files.Settings.Open_Action)
      return Operation_Result
   is
      Lookup : constant Files.Settings.Open_Actions.Action_Lookup_Result :=
        Files.Settings.Open_Actions.Lookup_Open_Action (Settings, To_String (Item.Filetype), Modifiers);
   begin
      Action := Empty_Action;
      if not Lookup.Found then
         Files.Model.Set_Error (Model, To_String (Lookup.Error_Key));
         return
           Make_Result
             (Operation_Missing_Open_Action,
              To_String (Lookup.Error_Key),
              To_String (Item.Full_Path));
      elsif Files.Settings.Open_Actions.Has_Unsafe_Placeholder_Usage (Lookup.Action) then
         return Unsafe_Open_Action (Model, To_String (Item.Full_Path));
      end if;
      Action := Files.Settings.Open_Actions.Expand_Placeholders (Lookup.Action, To_String (Item.Full_Path));
      return Make_Result (Operation_Success);
   end Item_Open_Action;
begin
   Actions.Clear;
   Paths.Clear;
   Result := Selection_Refusal (Model);
   if Result.Status /= Operation_Success then
      return;
   elsif Items.Is_Empty then
      Result := Disabled (Model, "error.selection.empty");
      return;
   end if;
   declare
      --  One item is the selected item; several must all be files.
      Targets : constant Files.Items.Item_Vectors.Vector :=
        (if Natural (Items.Length) > 1 then Items
         else Files.Items.Item_Vectors.To_Vector (Files.Model.Selection.Selected_Item (Model), 1));
      Action : Files.Settings.Open_Action;
   begin
      if Natural (Targets.Length) > 1 then
         for Item of Targets loop
            if Item.Kind = Files.Types.Directory_Item then
               Files.Model.Set_Error (Model, "error.open_action.multi_directory");
               Result :=
                 Make_Result
                   (Operation_Failed,
                    "error.open_action.multi_directory",
                    To_String (Item.Full_Path));
               return;
            end if;
         end loop;
      elsif Targets.First_Element.Kind = Files.Types.Directory_Item then
         Files.Model.Set_Error (Model, "");
         Paths.Append (Targets.First_Element.Full_Path);
         Result := Make_Result (Operation_Success, Path => To_String (Targets.First_Element.Full_Path));
         return;
      end if;
      for Item of Targets loop
         Result := Item_Open_Action (Item, Action);
         if Result.Status /= Operation_Success then
            Actions.Clear;
            Paths.Clear;
            return;
         end if;
         Actions.Append (Action);
         Paths.Append (Item.Full_Path);
      end loop;
      Files.Model.Set_Error (Model, "");
      Result :=
        Make_Result (Operation_Success, Path => To_String (Paths.First_Element), Action => Actions.First_Element);
   end;
end Prepare_Open_Actions;
