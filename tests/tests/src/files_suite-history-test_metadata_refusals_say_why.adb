with Files.Model.Creation;
with Files.Operations.Metadata;
with Files.File_Types;
with Files_Suite.Listings;
separate (Files_Suite.History)
   --  A permission edit the selection cannot take says why, by the one rule
   --  the info pane offers its editors by (Model.Selection.
   --  Metadata_Refusal_Of): nothing selected, several items, the pending
   --  row of a new file, the trash, a host that cannot, or an item whose
   --  permissions were not read -- not "nothing selected" for all of them.
   procedure Test_Metadata_Refusals_Say_Why (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use all type Files.Model.Selection.Metadata_Refusal;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model    : Files.Model.Window_Model;

      --  A folder of two files, read as listed or, Unread, with no mode read
      --  for either.
      procedure Prepare (Unread : Boolean := False) is
         Load : Files.File_System.Directory_Load_Result;
      begin
         Reset_Root;
         Write_File (Join (Root, "one.txt"), "one");
         Write_File (Join (Root, "two.txt"), "two");
         Load := Files_Suite.Listings.Load_Directory (Root, Settings);
         if Unread then
            for Item of Load.Items loop
               Item.Mode_Available := False;
            end loop;
         end if;
         Files.Model.Initialize (Model, Root, Load.Items, Root);
      end Prepare;

      --  The rule's reason for the selection now, and -- where the host has
      --  permissions, so the operation asks the same -- the key the edit is
      --  refused with.
      procedure Check (Label : String; Reason : Files.Model.Selection.Metadata_Refusal; Key : String) is
      begin
         Assert
           (Files.Model.Selection.Metadata_Refusal_Of
              (Model, Files.Model.Selection.Permissions_Metadata, Host_Supports => True) = Reason,
            Label & ": the rule's reason is " & Reason'Image);
         if Files.File_System.Permissions.Supports_Permissions then
            Assert
              (Files.Operations.Metadata.Toggle_Permission_Bit (Model, 8, Settings).Status
                 = Files.Operation_Results.Operation_Disabled,
               Label & ": the edit is refused");
            Assert (Files.Model.Last_Error_Key (Model) = Key,
                    Label & ": the refusal says " & Key & ", not " & Files.Model.Last_Error_Key (Model));
         end if;
      end Check;
   begin
      Prepare;
      Check ("nothing selected", Metadata_None_Selected, "error.selection.empty");

      Files.Model.Selection.Select_All_Visible (Model);
      Check ("two items", Metadata_Several_Selected, "error.metadata.single");

      Prepare;
      Files.Model.Creation.Begin_Create_File (Model, "draft.txt", Files.File_Types.Default_Classification);
      Assert (Files.Model.Selection.Includes_Temporary (Model), "the new file's row is selected");
      Check ("the pending row", Metadata_Create_Pending, "error.create.pending");

      Prepare;
      Select_Name (Model, "one.txt");
      Files.Model.Set_Current_Is_Trash (Model, True);
      Check ("in the trash", Metadata_In_Trash, "error.command.trash_view");

      Prepare (Unread => True);
      Select_Name (Model, "one.txt");
      Check ("no mode read", Metadata_Unread, "error.permissions.unavailable");

      --  A host that cannot change permissions: asked of the rule, as no
      --  test host can be made one.
      Prepare;
      Select_Name (Model, "one.txt");
      Assert
        (Files.Model.Selection.Metadata_Refusal_Of
           (Model, Files.Model.Selection.Permissions_Metadata, Host_Supports => False)
           = Metadata_Host_Unsupported,
         "a host that cannot is the reason");
      Assert
        (Files.Model.Selection.Metadata_Refusal_Of
           (Model, Files.Model.Selection.Permissions_Metadata, Host_Supports => True) = Metadata_Not_Refused,
         "one listed item on a host that can is editable");
   end Test_Metadata_Refusals_Say_Why;
