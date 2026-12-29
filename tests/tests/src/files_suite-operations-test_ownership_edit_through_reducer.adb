with Files.Events;
with Files.Model.Field_Selection;
with Guikit.Layout;
with Files.Model.Info_Pane;
with Files_Suite.Listings;
with Files.Input_Actions;
with Files.Operation_Results;
with Files.File_System.Permissions;
with Files.Controller.Testing;
with Hostkit.Metadata;
with Files_Suite.Support.Models;
separate (Files_Suite.Operations)
   procedure Test_Ownership_Edit_Through_Reducer (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings     : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Settings_Var : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Target       : constant String := Join (Root, "reducer_own.txt");
      Width        : constant Natural := 1400;
      Height       : constant Natural := 1000;
      Load         : Files.File_System.Directory_Load_Result;
      Model        : Files.Model.Window_Model;
      Uid, Gid     : Files.Types.Account_Id := 0;
      Avail        : Boolean := False;
      Found_Owner  : Boolean := False;
      Owner_X      : Natural := 0;
      Owner_Y      : Natural := 0;
   begin
      if not Files.File_System.Permissions.Supports_Ownership then
         Files_Suite.Support.Skip
           ("Test_Ownership_Edit_Through_Reducer", "this host has no POSIX owner and group to change");
         return;
      end if;

      Reset_Root;
      Write_File (Target, "reduce me");
      Hostkit.Metadata.File_Ownership (Target, Uid, Gid, Avail);
      Assert (Avail, "ownership of the temp file is readable");

      Load := Files_Suite.Listings.Load_Directory (Root, Settings);
      Files.Model.Initialize (Model, Root, Load.Items, Root);
      Select_Name (Model, "reducer_own.txt");
      Files.Model.Info_Pane.Toggle_Info_Pane (Model);

      declare
         Snapshot : constant Files.Rendering.View_Snapshot :=
           Files.Rendering.Build_Snapshot (Model, Settings);
         Frame    : constant Files.Rendering.Frame_Commands :=
           Files.Rendering.Build_Frame_Commands (Snapshot, Width, Height, 20);
      begin
         Assert (Snapshot.Ownership_Editable, "single non-trash selection is ownership-editable");
         for Index in 1 .. Natural (Frame.Ownership_Hits.Length) loop
            declare
               Cell : constant Files.Rendering.Ownership_Hit_Region :=
                 Frame.Ownership_Hits.Element (Positive (Index));
            begin
               if not Cell.Is_Group then
                  Found_Owner := True;
                  Owner_X := Cell.X + Cell.Width / 2;
                  Owner_Y := Cell.Y + Cell.Height / 2;
               end if;
            end;
         end loop;
      end;

      Assert (Found_Owner, "the owner value has a click hit region");

      declare
         Snapshot : constant Files.Rendering.View_Snapshot :=
           Files.Rendering.Build_Snapshot (Model, Settings);
         Action : constant Files.Input_Actions.Input_Action :=
           Files_Suite.Support.Models.Click_Action (Snapshot, Owner_X, Owner_Y, Width, Height);
         Reduce : Files.Interaction.Interaction_Result;
         Routed : Files.Controller.Controller_Result;
      begin
         Files_Suite.Support.Assert_Equal
           (Action.Kind,
            Files.Input_Actions.Ownership_Edit_Input_Action,
            "clicking the owner value yields an ownership-edit action");
         Assert (not Action.Edit_Group, "the owner action targets the owner (not group)");

         Files.Model.Info_Pane.Toggle_Info_Pane (Model);
         Files.Interaction.Apply_Input_Action
           (Model             => Model,
            Settings          => Settings_Var,
            Settings_Path     => "",
            Action            => Action,
            Modifiers         => Guikit.Input.No_Modifiers,
            Result            => Reduce);
         Assert
           (Files.Model.Focus (Model) /= Files.UI_Types.Focus_Ownership_Input,
            "a stale ownership action cannot focus an editor in a closed pane");

         Files.Model.Info_Pane.Toggle_Info_Pane (Model);

         Files.Interaction.Apply_Input_Action
           (Model             => Model,
            Settings          => Settings_Var,
            Settings_Path     => "",
            Action            => Action,
            Modifiers         => Guikit.Input.No_Modifiers,
            Result            => Reduce);

         Files_Suite.Support.Assert_Equal

           (Files.Model.Focus (Model),

            Files.UI_Types.Focus_Ownership_Input,

            "the reducer focuses the ownership editor");

         --  A press in the value being edited puts the caret there, and the
         --  pointer dragged from it selects.
         Files.Controller.Testing.Replace_Focused_Text (Model, "probe");
         declare
            Editing : constant Files.Rendering.View_Snapshot := Files.Rendering.Build_Snapshot (Model, Settings);
            Frame   : constant Files.Rendering.Frame_Commands :=
              Files.Rendering.Build_Frame_Commands (Editing, Width, Height, 20);
            Left    : Natural := 0;
            Press   : Files.Input_Actions.Input_Action;

            procedure Act (On : Files.Input_Actions.Input_Action) is
            begin
               Files.Interaction.Apply_Input_Action
                 (Model, Settings_Var, "", On, Guikit.Input.No_Modifiers, Result => Reduce);
            end Act;
         begin
            for Cell of Frame.Ownership_Hits loop
               if not Cell.Is_Group then
                  Left := Cell.X;
                  Owner_Y := Cell.Y + Cell.Height / 2;
               end if;
            end loop;
            Press := Files_Suite.Support.Models.Click_Action (Editing, Left, Owner_Y, Width, Height);
            Files_Suite.Support.Assert_Equal
              (Press.Kind, Files.Input_Actions.Text_Click_Input_Action, "a press in the edited owner is its text's");
            Act (Press);
            Act (Files.Events.Field_Drag_Action
                   (Editing, Frame, Files.UI_Types.Focus_Ownership_Input,
                    Left + 3 * Guikit.Layout.Caret_Advance_Width (20), Width, 20));
            Files_Suite.Support.Assert_Equal
              (Files.Model.Field_Selection.Selected_Text (Model), "pro", "the pointer dragged selects in it");
         end;

         --  Type the file's own numeric uid (a bare number is accepted as an
         --  id) and commit with Enter through the controller.
         Files.Controller.Testing.Replace_Focused_Text
           (Model, Files.Types.Account_Image (Uid));
         Routed := Files.Controller.Testing.Handle_Key (Model, Settings_Var, Guikit.Input.Key_Return);

         Files_Suite.Support.Assert_Equal

           (Routed.Operation.Status,

            Files.Operation_Results.Operation_Success,

            "committing the identity ownership edit through the reducer seam succeeds");
         Files_Suite.Support.Assert_Equal
           (Files.Model.Focus (Model),
            Files.UI_Types.Focus_None,
            "committing the ownership edit clears the editor focus");
      end;
   end Test_Ownership_Edit_Through_Reducer;
