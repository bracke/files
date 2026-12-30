with Files.Operations.Navigation;
with Files.Model.Recent;
with Files.Overlays.Settings_Form;
with Files.Operation_Results;
with Files.Settings.Path_References;
separate (Files.Controller)
function Apply_Settings_Command
  (Id            : Files.Commands.Settings_Command_Id;
   Model         : in out Files.Model.Window_Model;
   Settings      : in out Files.Settings.Settings_Model;
   Settings_Path : String)
   return Controller_Result
is
begin
   case Id is
      when Files.Commands.Save_Settings_Command =>
         return Save_Settings (Model, Settings, Settings_Path);
      when Files.Commands.Reset_Settings_Command =>
         --  The reset command (palette, shortcut): back to defaults,
         --  shortcuts included, saved when that changes anything -- the rule
         --  the pane's own Reset button follows (Settings_Form.Reset_Draft).
         --  Status_Of disables it while the pane is closed.
         if Files.Overlays.Settings_Form.Reset_Draft (Model) then
            declare
               Saved : Controller_Result := Save_Settings (Model, Settings, Settings_Path);
            begin
               Saved.Command := Id;
               return Saved;
            end;
         end if;
         declare
            Unchanged : Files.Operation_Results.Operation_Result := Empty_Operation;
         begin
            Unchanged.Status := Files.Operation_Results.Operation_Success;
            return Make_Result (Controller_Command_Executed, Id, Unchanged);
         end;
      when Files.Commands.Toggle_Hidden_Files_Command =>
         return Toggle_Hidden_Files (Model, Settings, Settings_Path);
      when Files.Commands.Toggle_Show_Extensions_Command =>
         return Toggle_Show_Extensions (Model, Settings, Settings_Path);
      when Files.Commands.Toggle_Free_Space_Display_Command =>
         return Toggle_Free_Space_Display (Model, Settings, Settings_Path);
      when Files.Commands.Toggle_Favorite_Command =>
         declare
            Selected : constant Files.Items.Item_Vectors.Vector :=
              Files.Model.Selection.Selected_Items (Model);
            Paths    : Files.Types.String_Vectors.Vector;
         begin
            for Item of Selected loop
               Paths.Append (Item.Full_Path);
            end loop;
            --  No selection: the current folder, as the path bar's star stars
            --  it (Toggle_Folder_Favorite). Too many favorites to load again:
            --  refused whole (Commit_Settings). Favorites are tree roots: the
            --  commit has a tree shown follow.
            return
              Apply_Settings_Change
                (Id, Model, Settings,
                 (if Selected.Is_Empty then With_Folder_Favorite_Toggled (Model, Settings)
                  else Files.Settings.Path_References.Toggled_Favorites (Settings, Paths)),
                 Settings_Path);
         end;
      when Files.Commands.Save_Search_Command
         | Files.Commands.Rename_Saved_Search_Command
         | Files.Commands.Remove_Saved_Search_Command =>
         return Change_Saved_Searches (Id, Model, Settings, Settings_Path);
      when Files.Commands.Column_Command_Id =>
         return
           Apply_Settings_Change
             (Id, Model, Settings,
              Files.Settings.Toggle_Column (Settings, Files.Commands.Column_Of (Id)), Settings_Path);
      when Files.Commands.Cycle_Group_By_Command =>
         return
           Apply_Settings_Change (Id, Model, Settings, Files.Settings.Cycle_Group_By (Settings), Settings_Path);
      when Files.Commands.Cycle_Theme_Command =>
         return Apply_Settings_Change (Id, Model, Settings, Files.Settings.Cycle_Theme (Settings), Settings_Path);
      when Files.Commands.Clear_Recent_Command =>
         declare
            Updated : Files.Settings.Settings_Model := Settings;
            Saved   : Controller_Result;
         begin
            Files.Settings.Path_References.Clear_Recent (Updated);
            Saved := Apply_Settings_Change (Id, Model, Settings, Updated, Settings_Path);
            --  Rebuild the (now empty) recent view in place so it reflects the
            --  cleared list without leaving the view or touching history,
            --  saying what the save reported as every reload says it.
            declare
               Listed : constant Files.Operation_Results.Operation_Result :=
                 Files.Operations.Navigation.Relist_Recent_Saying
                   (Model, Settings, Files.Model.Last_Error_Key (Model), Files.Model.Last_Error_Path (Model));
               pragma Unreferenced (Listed);
            begin
               null;
            end;
            return Saved;
         end;
   end case;
end Apply_Settings_Command;
