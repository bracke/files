with Files.Operations.Editing;
with Files.Operations.Metadata;
with Files.Operations.Navigation;
with Files.Settings.Drafts;
with Files.Model.Creation;
with Files.Operation_Results;
with Files.Controller.Operation_Commands;
separate (Files.Controller)
   function Commit_Focused_Text
     (Model     : in out Files.Model.Window_Model;
      Settings  : Files.Settings.Settings_Model;
      Modifiers : Guikit.Input.Modifier_Set)
      return Controller_Result
   is
      Operation : Files.Operation_Results.Operation_Result := Empty_Operation;
   begin
      case Files.Model.Focus (Model) is
         when Files.UI_Types.Focus_Path_Input =>
            Operation := Files.Operations.Navigation.Commit_Path_Input (Model, Settings);
            return Make_Result (Controller_Command_Executed, Files.Commands.Focus_Path_Input_Command, Operation);
         when Files.UI_Types.Focus_Filter_Input =>
            Files.Model.Cancel_Focus_Or_Edit (Model);
            --  Enter runs the search where the query looks further than the
            --  shown folder: as chosen in the search bar, or by an in: term.
            if not Files.Model.Filtering.Asks_Nothing (Model)
              and then Files.Model.Filtering.Looks_Further (Model)
            then
               Operation :=
                 Operation_Commands.Run_Search
                   (Model, Settings,
                    (if Files.Model.Filtering.Choices_Of (Model).In_Contents then Files.UI_Types.Search_Contents
                     else Files.UI_Types.Search_Names));
               return Make_Result (Controller_Command_Executed, Files.Commands.Focus_Filter_Input_Command, Operation);
            end if;
            Operation.Status := Files.Operation_Results.Operation_Success;
            return Make_Result (Controller_Command_Executed, Files.Commands.Focus_Filter_Input_Command, Operation);
         when Files.UI_Types.Focus_Rename_Input =>
            if Files.Model.Creation.Temporary_Item_Is_Active (Model) then
               Operation := Files.Operations.Editing.Commit_Create_File (Model, Settings);
            else
               Operation := Files.Operations.Editing.Commit_Rename (Model, Settings);
            end if;
            return Make_Result (Controller_Command_Executed, Files.Commands.Rename_Selected_Items_Command, Operation);
         when Files.UI_Types.Focus_Command_Palette =>
            return Activate_Palette_Command (Model, Settings, Modifiers);
         when Files.UI_Types.Focus_Settings_Input =>
            declare
               Saved  : constant Files.Settings.Settings_Model := Files.Model.Settings_Pane.Saved_Of (Model);
               Draft  : Files.Settings.Settings_Draft := Files.Model.Settings_Pane.Draft_Of (Model);
               --  Checked and applied in one: the verdict and what a save
               --  would write.
               Parsed : constant Files.Settings.Settings_Parse_Result :=
                 Files.Settings.Drafts.Apply_Draft (Saved, Draft);
            begin
               if Parsed.Success then
                  Draft.Valid := True;
                  Draft.Error_Key := Null_Unbounded_String;
                  Files.Model.Set_Error (Model, "");
                  Operation.Status := Files.Operation_Results.Operation_Success;
                  --  A committed edit is saved, as every other control's
                  --  change is, when the file would hold something new;
                  --  Save_Settings reports how that went.
                  if Files.Overlays.Settings_Form.Needs_Save (Saved, Parsed.Settings) then
                     Files.Overlays.Settings_Form.Set_Draft (Model, Draft);
                     return Make_Result (Controller_Needs_Settings_Path, Files.Commands.Save_Settings_Command);
                  end if;
               else
                  Draft.Valid := False;
                  Draft.Error_Key := Parsed.Error_Key;
                  Files.Model.Set_Error (Model, To_String (Parsed.Error_Key));
                  Operation.Status := Files.Operation_Results.Operation_Failed;
                  Operation.Error_Key := Parsed.Error_Key;
               end if;
               Files.Overlays.Settings_Form.Set_Draft (Model, Draft);
            end;
            return
              Make_Result
                (Controller_Command_Executed,
                 Files.Commands.Toggle_Settings_Pane_Command,
                 Operation);
         when Files.UI_Types.Focus_Regexp_Helper =>
            --  Enter in a field takes the expression over, as its button does.
            return
              (if Files.Overlays.Regexp_Helper.Can_Accept (Model) then Accept_Regexp (Model, Settings)
               else Make_Result (Controller_Ignored));
         when Files.UI_Types.Focus_Ownership_Input =>
            return Make_Result
              (Controller_Command_Executed, Files.Commands.No_Command,
               Files.Operations.Metadata.Commit_Ownership_Input (Model, Settings));
         when Files.UI_Types.Focus_Preview_Search =>
            Files.Model.Quick_Look.Step_Search (Model, Forward => True);
            return Make_Result (Controller_Text_Updated);
         when Files.UI_Types.Focus_None =>
            --  Return over the grid opens the selection.
            return Execute_Non_Settings_Command
              (Files.Commands.Open_Selected_Items_Command, Model, Settings, Modifiers);
      end case;
   end Commit_Focused_Text;
