with Files.Prompts;
with Files.Operations.Archives;
with Files.File_System;
with Files.File_Types;
with Files.Items;
with Hostkit.Fs;
with Files.Model.Handover;
with Files.Model.Network;
with Files.Controller.Clipboard_Text;
with Files.Model.Info_Pane;
with Files.Model.Filtering;
with Files.Commands; use Files.Commands;
with Files.Model.Rename;
with Files.Model.Selection;
with Files.Preference_Types;
with Files.Model.Clipboard;
with Files.Model.Command_Palette;
with Files.Model.Label_Picker;
with Files.Model.Search_Bar;
with Files.Model.Sort_Menu;
separate (Files.Controller)
   procedure Execute_Pure_Command
     (Id    : Files.Commands.Pure_Command_Id;
      Model : in out Files.Model.Window_Model)
   is
   begin
      case Id is
         when No_Command =>
            null;
         when Select_Small_Icons_Command =>
            Files.Model.Set_View_Mode (Model, Files.Preference_Types.Small_Icons);
         when Select_Large_Icons_Command =>
            Files.Model.Set_View_Mode (Model, Files.Preference_Types.Large_Icons);
         when Select_Details_Command =>
            Files.Model.Set_View_Mode (Model, Files.Preference_Types.Details);
         when Toggle_Info_Pane_Command =>
            Files.Model.Info_Pane.Toggle_Info_Pane (Model);
         when Toggle_Sort_Menu_Command =>
            Files.Model.Sort_Menu.Toggle (Model);
         when Sort_Command_Id =>
            Files.Model.Select_Sort_Field (Model, Sort_Field_For (Id));
         when Focus_Path_Input_Command =>
            Files.Model.Focus_Path_Input (Model);
            Files.Model.Set_Error (Model, "");
         when Rename_Selected_Items_Command =>
            Files.Model.Rename.Toggle (Model);
         when Focus_Filter_Input_Command =>
            --  A preview's window has a search field where a window's filter is.
            if Files.Model.Quick_Look.Is_Window (Model) then
               Files.Model.Quick_Look.Focus_Search (Model);
            else
               Files.Model.Focus_Filter_Input (Model);
            end if;
            Files.Model.Set_Error (Model, "");
         when Open_Command_Palette_Command =>
            Files.Model.Command_Palette.Toggle (Model);
            Files.Model.Set_Error (Model, "");
         when Clear_Filter_Command =>
            Files.Model.Filtering.Clear_Filter (Model);
         when Stop_Search_Command =>
            Files.Refresh.Stop_Search (Model);
         when Toggle_Search_Bar_Command =>
            Files.Model.Search_Bar.Toggle (Model);
            Files.Model.Set_Error (Model, "");
         when Select_All_Command =>
            if Files.Model.Quick_Look.Is_Searchable (Model) then
               Files.Model.Quick_Look.Select_All_Text (Model);
            else
               Files.Model.Selection.Select_All_Visible (Model);
            end if;
         when Invert_Selection_Command =>
            Files.Model.Selection.Invert (Model);
         when Deselect_All_Command =>
            Files.Model.Selection.Deselect_All (Model);
         when Select_Matching_Command =>
            Files.Model.Command_Palette.Open_Prompt (Model, Files.Model.Prompt_Select_Matching);
            Files.Model.Set_Error (Model, "");
         when Compute_Checksum_Command =>
            Files.Model.Info_Pane.Request_Checksum (Model);
         when Verify_Checksum_Command =>
            Files.Model.Command_Palette.Open_Prompt (Model, Files.Model.Prompt_Verify_Checksum);
            Files.Model.Set_Error (Model, "");
         when Change_Date_Command =>
            declare
               Item : constant Files.Items.Directory_Item := Files.Model.Selection.Selected_Item (Model);
            begin
               Files.Model.Command_Palette.Open_Prompt (Model, Files.Model.Prompt_Change_Date);
               --  The time it has, to be changed.
               if Item.Modified_Available then
                  Files.Model.Command_Palette.Offer_Query (Model, Files.Prompts.Time_Text (Item.Modified_Time));
               end if;
               Files.Model.Set_Error (Model, "");
            end;
         when Resize_Pictures_Command =>
            Files.Model.Command_Palette.Open_Prompt (Model, Files.Model.Prompt_Resize_Pictures);
            Files.Model.Set_Error (Model, "");
         when Crop_Pictures_Command =>
            Files.Model.Command_Palette.Open_Prompt (Model, Files.Model.Prompt_Crop_Pictures);
            Files.Model.Set_Error (Model, "");
         when Take_Pages_Command =>
            Files.Model.Command_Palette.Open_Prompt (Model, Files.Model.Prompt_Take_Pages);
            Files.Model.Set_Error (Model, "");
         when Set_Tree_Permissions_Command =>
            Files.Model.Command_Palette.Open_Prompt (Model, Files.Model.Prompt_Tree_Permissions);
            Files.Model.Set_Error (Model, "");
         when Encrypt_Selected_Command =>
            Files.Model.Command_Palette.Open_Prompt (Model, Files.Model.Prompt_Encrypt);
            Files.Model.Set_Error (Model, "");
         when Erase_Selected_Command =>
            Files.Model.Command_Palette.Open_Prompt (Model, Files.Model.Prompt_Erase);
            Files.Model.Set_Error (Model, "");
         when Edit_Sound_Details_Command =>
            Files.Model.Command_Palette.Ask_Sound_Field (Model, Files.Model.Selection.Selected_Item (Model));
            Files.Model.Set_Error (Model, "");
         when Compare_Folders_Command =>
            declare
               Folders : constant Files.Items.Item_Vectors.Vector := Files.Model.Selection.Outermost_Items (Model);
            begin
               Files.Model.Command_Palette.Ask_Sync
                 (Model, To_String (Folders.First_Element.Full_Path), To_String (Folders.Last_Element.Full_Path));
               Files.Model.Set_Error (Model, "");
            end;
         when Set_As_Background_Command =>
            Files.Model.Handover.Ask (Model, Files.UI_Types.Set_As_Background);
            Files.Model.Set_Error (Model, "");
         when Send_By_Mail_Command =>
            Files.Model.Handover.Ask (Model, Files.UI_Types.Send_By_Mail);
            Files.Model.Set_Error (Model, "");
         when Send_By_Bluetooth_Command =>
            Files.Model.Handover.Ask (Model, Files.UI_Types.Send_By_Bluetooth);
            Files.Model.Set_Error (Model, "");
         when Show_On_Map_Command =>
            Files.Model.Handover.Ask (Model, Files.UI_Types.Show_On_Map);
            Files.Model.Set_Error (Model, "");
         when Toggle_Space_Overview_Command =>
            Files.Model.Listing_Totals.Show_Space (Model, not Files.Model.Listing_Totals.Space_Is_Shown (Model));
            Files.Model.Set_Error (Model, "");
         when Extract_Entry_Command =>
            Files.Model.Command_Palette.Ask_Archive_Entry (Model, Files.Model.Selection.Selected_Item (Model));
            Files.Model.Set_Error (Model, "");
         when Compress_Protected_Command =>
            Files.Model.Command_Palette.Open_Prompt (Model, Files.Model.Prompt_New_Password);
            Files.Model.Set_Error (Model, "");
         when Add_To_Archive_Command =>
            declare
               Found : Files.Items.Item_Vectors.Vector;
            begin
               --  The archives the view shows that are not to be added themselves.
               for Row of Files.Model.Visible_Rows (Model) loop
                  if not Row.Selected
                    and then Row.Item.Kind in Files.Types.Regular_File_Item
                    and then Files.Operations.Archives.Can_Be_Added_To (To_String (Row.Item.Name))
                  then
                     Found.Append (Row.Item);
                  end if;
               end loop;
               Files.Model.Command_Palette.Ask_Archive_To_Add_To (Model, Found);
               Files.Model.Set_Error (Model, "");
            end;
         when New_From_Template_Command =>
            declare
               Folder : constant String := Hostkit.Fs.Templates_Directory;
               Found  : Files.Items.Item_Vectors.Vector;
            begin
               --  Only their names and places are wanted, not how the
               --  settings would show them.
               if Folder /= "" then
                  Found :=
                    Files.File_System.Load_Directory
                      (Folder, Files.File_Types.Default_Classification, (others => <>)).Items;
               end if;
               Files.Model.Command_Palette.Ask_Template (Model, Found, Folder);
               Files.Model.Set_Error (Model, "");
            end;
         when Connect_To_Server_Command =>
            Files.Model.Command_Palette.Open_Prompt (Model, Files.Model.Prompt_Connect_Server);
            Files.Model.Network.Mark_Known_Servers_Stale (Model);
            Files.Model.Set_Error (Model, "");
         when Rename_Many_Command =>
            Files.Model.Command_Palette.Open_Prompt (Model, Files.Model.Prompt_Rename_Many);
            Files.Model.Set_Error (Model, "");
         when Copy_Path_Command =>
            --  Building the newline-joined selection paths is pure; the shell
            --  reads the recorded request and writes the system clipboard.
            Files.Model.Clipboard.Set_System_Request
              (Model, Clipboard_Text.Joined_Full_Paths (Files.Model.Selection.Selected_Items (Model)));
            Files.Model.Set_Error (Model, "");
         when Set_Color_Label_Command =>
            --  Opening the swatch picker is pure model state; the chosen label is
            --  applied and persisted through the settings-write seam when the
            --  user clicks a swatch.
            Files.Model.Label_Picker.Open (Model);
            Files.Model.Set_Error (Model, "");
      end case;
   end Execute_Pure_Command;
