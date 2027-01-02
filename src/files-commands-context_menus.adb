with Files.Settings.Own_Commands;

package body Files.Commands.Context_Menus is

   function Context_Menu_Rows_For
     (Target           : Files.UI_Types.Context_Menu_Target;
      Listed_Elsewhere : Boolean;
      In_Trash         : Boolean := False;
      In_Recent        : Boolean := False;
      Two_Files        : Boolean := False;
      One_Folder       : Boolean := False;
      Several          : Boolean := False;
      One_File         : Boolean := False;
      Pictures         : Boolean := False;
      Two_Folders      : Boolean := False;
      PDFs             : Boolean := False;
      One_PDF          : Boolean := False;
      Sound            : Boolean := False;
      Last_Tab         : Boolean := False;
      Only_Tab         : Boolean := False;
      Elevation        : Boolean := False;
      Split            : Boolean := False;
      Own_Commands     : Natural := 0;
      Handover         : Files.UI_Types.Handover_Offers := (others => <>))
      return Context_Menu_Rows
   is
      Result : Context_Menu_Rows;

      procedure Add (Command : Command_Id) is
      begin
         Result.Count := Result.Count + 1;
         Result.Rows (Result.Count) := (Kind => Menu_Command, Command => Command);
      end Add;

      procedure Separator is
      begin
         Result.Count := Result.Count + 1;
         Result.Rows (Result.Count) := (Kind => Menu_Separator, Command => No_Command);
      end Separator;
   begin
      case Target is
         when Files.UI_Types.Context_Menu_Item =>
            if In_Trash then
               --  What works on a trashed item, and nothing else.
               Add (Open_Selected_Items_Command);
               Add (Open_With_Command);
               Separator;
               Add (Copy_Selected_Items_Command);
               Separator;
               Add (Restore_From_Trash_Command);
               Add (Delete_Selected_Permanently_Command);
               return Result;
            end if;
            Add (Open_Selected_Items_Command);
            Add (Open_With_Command);
            for Index in 1 .. Natural'Min (Own_Commands, Files.Settings.Own_Commands.Most_In_Menu) loop
               Add (Command_Id'Val (Command_Id'Pos (Own_Command_1) + Index - 1));
            end loop;
            Add (Run_Own_Command);
            if One_Folder then
               Add (Open_In_New_Tab_Command);
               Add (Open_In_New_Window_Command);
               if Elevation then
                  Add (Open_As_Administrator_Command);
               end if;
            end if;
            if Listed_Elsewhere then
               Add (Open_Containing_Folder_Command);
            end if;
            if Two_Files then
               Add (Compare_Selected_Files_Command);
            end if;
            if Two_Folders then
               Add (Compare_Folders_Command);
            end if;
            if PDFs then
               Add (Join_PDFs_Command);
            end if;
            if One_PDF then
               Add (Take_Pages_Command);
            end if;
            if One_File then
               Add (Compute_Checksum_Command);
               Add (Verify_Checksum_Command);
            end if;
            Separator;
            Add (Toggle_Favorite_Command);
            Add (Set_Color_Label_Command);
            Add (Edit_Note_Command);
            Separator;
            Add (Copy_Selected_Items_Command);
            Add (Cut_Selected_Items_Command);
            Add (Copy_Path_Command);
            Add (Copy_To_Command);
            Add (Move_To_Command);
            if Split then
               Add (Copy_To_Other_Pane_Command);
               Add (Move_To_Other_Pane_Command);
            end if;
            Add (Duplicate_Selected_Command);
            Separator;
            Add (Compress_Zstandard_Command);
            Add (Compress_Zip_Command);
            Add (Compress_7z_Command);
            Add (Compress_Protected_Command);
            Add (Encrypt_Selected_Command);
            Add (Add_To_Archive_Command);
            Add (Extract_Archive_Command);
            if One_File then
               Add (Extract_Entry_Command);
            end if;
            Separator;
            Add (Create_Symlink_Command);
            Add (Create_Hardlink_Command);
            if One_Folder then
               Add (Set_Tree_Permissions_Command);
            end if;
            Separator;
            if Pictures or else Handover.Background or else Handover.Map then
               if Pictures then
                  Add (Rotate_Left_Command);
                  Add (Rotate_Right_Command);
                  Add (Resize_Pictures_Command);
                  Add (Crop_Pictures_Command);
                  Add (Remove_Picture_Details_Command);
                  Add (Convert_To_PNG_Command);
                  Add (Convert_To_JPEG_Command);
               end if;
               if Handover.Background then
                  Add (Set_As_Background_Command);
               end if;
               if Handover.Map then
                  Add (Show_On_Map_Command);
               end if;
               Separator;
            end if;
            if Handover.Mail or else Handover.Bluetooth then
               if Handover.Mail then
                  Add (Send_By_Mail_Command);
               end if;
               if Handover.Bluetooth then
                  Add (Send_By_Bluetooth_Command);
               end if;
               Separator;
            end if;
            if Sound then
               Add (Edit_Sound_Details_Command);
            end if;
            Add (Rename_Selected_Items_Command);
            if Several then
               Add (Rename_Many_Command);
            end if;
            Add (Delete_Selected_Items_Command);
         when Files.UI_Types.Context_Menu_Empty =>
            if In_Trash then
               Add (Refresh_Directory_Command);
               Separator;
               Add (Empty_Trash_Command);
               return Result;
            end if;
            Add (Create_File_Command);
            Add (New_Folder_Command);
            Add (New_From_Template_Command);
            Add (Paste_Items_Command);
            Separator;
            Add (Select_All_Command);
            Add (Select_Matching_Command);
            Add (Toggle_Slideshow_Command);
            if not In_Recent then
               Add (Find_Duplicates_Command);
               Add (Find_Empty_Folders_Command);
               Add (Find_Broken_Links_Command);
               Add (Toggle_Space_Overview_Command);
            end if;
            Separator;
            Add (Open_Terminal_Command);
            if Elevation and then not In_Recent then
               Add (Open_As_Administrator_Command);
            end if;
            Add (Refresh_Directory_Command);
            if In_Recent then
               Separator;
               Add (Clear_Recent_Command);
            end if;
         when Files.UI_Types.Context_Menu_Header =>
            for Column in Files.Preference_Types.Optional_Detail_Column loop
               Add (Column_Command (Column));
            end loop;
            Separator;
            Add (Cycle_Group_By_Command);
         when Files.UI_Types.Context_Menu_Tab =>
            --  Only what works on this tab; opening a closed one again stays,
            --  disabled when there is none.
            Add (New_Tab_Command);
            Add (Reopen_Closed_Tab_Command);
            Separator;
            Add (Close_Tab_Command);
            if not Only_Tab then
               Add (Close_Other_Tabs_Command);
            end if;
            if not Last_Tab then
               Add (Close_Tabs_To_Right_Command);
            end if;
            Separator;
            Add (Toggle_Split_View_Command);
            if not Only_Tab then
               Add (Move_Tab_To_Window_Command);
            end if;
         when Files.UI_Types.Context_Menu_Preview =>
            Add (Copy_Selected_Items_Command);
            Add (Select_All_Command);
         when Files.UI_Types.Context_Menu_Search =>
            Add (Open_Saved_Search_Command);
            Separator;
            Add (Rename_Saved_Search_Command);
            Add (Remove_Saved_Search_Command);
         when Files.UI_Types.Context_Menu_None =>
            null;
      end case;

      return Result;
   end Context_Menu_Rows_For;

end Files.Commands.Context_Menus;
