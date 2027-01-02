with Files.Model.Info_Pane;
with Files.Model.Status_Samples;
with Files.Model.Ownership_Input;
with Files.File_System_Types;
with Files.Settings.Path_References;
separate (Files.Rendering.Build_Snapshot_Into)
   --  The info pane's rows: one per selected item, up to Max_Info_Items, and
   --  whether the single selected item's permissions and owner can be edited.
   procedure Snapshot_Info_Pane is
      --  The info pane shows at most Max_Info_Items: only those are copied.
      Items : constant Files.Items.Item_Vectors.Vector :=
        Files.Model.Selection.Selected_Items (Model, Limit => Max_Info_Items);

      Paths : constant Files.Settings.Path_References.Path_Index :=
        Files.Settings.Path_References.Index_Paths (Settings, Files.Model.Status_Samples.Name_Folding (Model));

      function Build_Info
        (Item : Files.Items.Directory_Item)
         return Info_Snapshot
      is
         Is_Directory : constant Boolean := Item.Kind = Files.Types.Directory_Item;
         Info : Info_Snapshot :=
           (Item            => Item,
            Is_Directory    => Is_Directory,
            Filetype_Detail => Filetype_Detail (Item),
            Filetype_Extra  => Filetype_Extra (Item),
            Note            =>
              To_Unbounded_String
                (Files.Settings.Path_References.Note_Of (Paths, To_String (Item.Full_Path))),
            others          => <>);
      begin
         if Is_Directory
           and then Files.Model.Folder_Sizes.Cached_For (Model, To_String (Item.Full_Path))
         then
            Info.Folder_Size := Files.Model.Folder_Sizes.Value (Model, To_String (Item.Full_Path));
         end if;

         --  Owner/group names as the window layer sampled them into the
         --  model; an id not sampled yet shows as its number.
         if Item.Ownership_Available then
            Info.Owner_Name :=
              To_Unbounded_String
                (Files.Model.Status_Samples.Account_Name (Model, Files.File_System_Types.User_Account, Item.Owner_Id));
            Info.Group_Name :=
              To_Unbounded_String
                (Files.Model.Status_Samples.Account_Name (Model, Files.File_System_Types.Group_Account, Item.Group_Id));
         end if;

         return Info;
      end Build_Info;

      Single_Item : constant Files.Items.Directory_Item :=
        Files.Model.Selection.Selected_Item (Model);
   begin
      --  By the rule the operations check, over what the window sampled of
      --  the host, so the pane never offers an edit the operation refuses.
      Snapshot.Permissions_Editable :=
        Files.Model.Selection.Metadata_Editable
          (Model, Files.Model.Selection.Permissions_Metadata,
           Host_Supports => Files.Model.Status_Samples.Permissions_Supported (Model));

      Snapshot.Ownership_Editable :=
        Files.Model.Selection.Metadata_Editable
          (Model, Files.Model.Selection.Ownership_Metadata,
           Host_Supports => Files.Model.Status_Samples.Ownership_Supported (Model));

      if Items.Is_Empty then
         Snapshot.Selected_Info.Append (Build_Info (Single_Item));
      else
         --  The coalesced pane lists one row per item per field, and is
         --  laid out and drawn on every rebuild (hover included). Past a
         --  hundred items the list is unreadable anyway, while Select All
         --  in a large folder formatted every item's dates and sizes per
         --  mouse move; the selection count shows the full extent.
         for Item of Items loop
            exit when Natural (Snapshot.Selected_Info.Length) >= Max_Info_Items;
            Snapshot.Selected_Info.Append (Build_Info (Item));
         end loop;
      end if;

      --  The single item's checksum, once asked for.
      if Natural (Snapshot.Selected_Info.Length) = 1 then
         declare
            Shown : Info_Snapshot := Snapshot.Selected_Info.First_Element;
            State : Files.Model.Checksum_State;
         begin
            Files.Model.Info_Pane.Checksum_For (Model, Shown.Item, State, Shown.Checksum_Hex);
            Shown.Checksum :=
              (case State is
                  when Files.Model.Checksum_None => No_Checksum,
                  when Files.Model.Checksum_Wanted => Checksum_Reading,
                  when Files.Model.Checksum_Ready => Checksum_Read,
                  when Files.Model.Checksum_Failed => Checksum_Unreadable);
            Shown.Checksum_Expected :=
              Ada.Strings.Unbounded.To_Unbounded_String (Files.Model.Info_Pane.Checksum_Expected (Model));
            if Shown.Checksum /= No_Checksum then
               Snapshot.Selected_Info.Replace_Element (Snapshot.Selected_Info.First_Index, Shown);
            end if;
         end;
      end if;

      --  Reflect an active ownership edit on the single selected item so
      --  the info pane shows the editor buffer and draws the caret.
      if Snapshot.Ownership_Editable
        and then Natural (Snapshot.Selected_Info.Length) = 1
        and then Files.Model.Focus (Model) = Files.UI_Types.Focus_Ownership_Input
      then
         declare
            Editing : Info_Snapshot := Snapshot.Selected_Info.First_Element;
         begin
            Editing.Ownership_Buffer :=
              To_Unbounded_String (Files.Model.Ownership_Input.Ownership_Input_Text (Model));
            if Files.Model.Ownership_Input.Ownership_Editing_Group (Model) then
               Editing.Group_Editing := True;
            else
               Editing.Owner_Editing := True;
            end if;
            Snapshot.Selected_Info.Replace_Element
              (Snapshot.Selected_Info.First_Index, Editing);
         end;
      end if;
   end Snapshot_Info_Pane;
