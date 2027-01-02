with Files.Model.Handover;
with Files.Model.Tabs;
with Files.UI_Types;
separate (Files.Commands.Status.Status_Of)
   function Selection_Status (Command : Selection_Command) return Command_Status is
   begin
      case Command is
         when Delete_Selected_Items_Command
            | Cut_Selected_Items_Command
            | Duplicate_Selected_Command
            | Compress_Zip_Command
            | Compress_7z_Command
            | Compress_Zstandard_Command
            | Compress_Gzip_Command
            | Compress_Xz_Command
            | Compress_Protected_Command
            | Encrypt_Selected_Command
            | Add_To_Archive_Command
            | Change_Date_Command =>
            return All_Of (Real_Selection, Not_Trash_View);
         when Open_Selected_Items_Command
            | Open_With_Command
            | Run_Own_Command
            | Own_Command_Id
            | Delete_Selected_Permanently_Command
            | Generate_Thumbnails_Command
            | Erase_Selected_Command =>
            return Real_Selection;
         when Copy_Selected_Items_Command =>
            --  In a text or document preview, the text selected there.
            return
              (if Files.Model.Quick_Look.Is_Searchable (Model)
               then Require (Files.Model.Quick_Look.Has_Selection (Model))
               else Real_Selection);
         when Extract_Entry_Command =>
            --  One archive, asked about in a prompt.
            return
              All_Of
                (Real_Selection, Not_Trash_View,
                 Require
                   (Files.Model.Selection.One_File_Selected (Model) and then Files.Model.Selection.Has_Archive (Model),
                    Not_Archive_Reason));
         when Extract_Archive_Command =>
            --  The selection is scanned for an archive only once the cheap
            --  checks pass: an actual is evaluated whether or not it is needed.
            declare
               Base : constant Command_Status := All_Of (Real_Selection, Not_Trash_View);
            begin
               return
                 (if not Base.Enabled then Base
                  else Require (Files.Model.Selection.Has_Archive (Model), Not_Archive_Reason));
            end;
         when Copy_To_Command
            | Move_To_Command
            | Create_Symlink_Command
            | Create_Hardlink_Command
            | Copy_Path_Command
            | Set_Color_Label_Command
            | Edit_Note_Command =>
            --  These act on the current selection in an ordinary directory:
            --  copying/moving or linking the trash payload or the virtual recent
            --  list is not offered.
            return All_Of (Real_Selection, Ordinary_View);
         when Copy_To_Other_Pane_Command | Move_To_Other_Pane_Command =>
            --  Into the folder the other pane shows, when that is another.
            return
              All_Of
                (Real_Selection, Ordinary_View,
                 Require
                   (Files.Model.Tabs.Other_Pane (Model) /= ""
                    and then Files.Model.Tabs.Other_Pane (Model) /= Files.Model.Current_Path (Model)));
         when Select_All_Command | Invert_Selection_Command =>
            if Command = Select_All_Command and then Files.Model.Quick_Look.Is_Searchable (Model) then
               return Require (Files.Model.Quick_Look.Has_Text (Model));
            end if;
            return All_Of (Require (Files.Model.Visible_Count (Model) > 0), No_Pending_Create);
         when Deselect_All_Command =>
            return Require (Files.Model.Selection.Selected_Count (Model) > 0);
         when Select_Matching_Command =>
            return All_Of (Require (Files.Model.Visible_Count (Model) > 0), No_Pending_Create);
         when Rotate_Left_Command | Rotate_Right_Command | Remove_Picture_Details_Command =>
            --  Pictures turned without loss; others selected are passed over.
            return
              All_Of
                (Real_Selection, Not_Trash_View,
                 Require (Files.Model.Selection.Includes_Turnable_Picture (Model), Not_Turnable_Reason));
         when Resize_Pictures_Command | Convert_To_PNG_Command | Convert_To_JPEG_Command | Crop_Pictures_Command =>
            --  Any picture there is a decoder for; what is none is passed over.
            return
              All_Of
                (Real_Selection, Not_Trash_View,
                 Require (Files.Model.Selection.Includes_Picture (Model), No_Picture_Reason));
         when Join_PDFs_Command =>
            return
              All_Of
                (Real_Selection, Not_Trash_View, Require (Files.Model.Selection.Several_PDFs_Selected (Model)));
         when Take_Pages_Command =>
            return
              All_Of (Real_Selection, Not_Trash_View, Require (Files.Model.Selection.One_PDF_Selected (Model)));
         when Set_Tree_Permissions_Command =>
            return
              All_Of
                (Real_Selection, Not_Trash_View, Require (Files.Model.Selection.Permissions_Can_Change (Model)));
         when Toggle_Space_Overview_Command =>
            return Not_Recent_View;
         when Connect_To_Server_Command =>
            --  Always: the address is asked for.
            return Enabled;
         when Compute_Checksum_Command | Verify_Checksum_Command =>
            --  One file, its bytes read in the background.
            return All_Of (Not_Trash_View, Require (Files.Model.Selection.One_File_Selected (Model)));
         when Set_As_Background_Command | Send_By_Mail_Command | Send_By_Bluetooth_Command | Show_On_Map_Command =>
            --  Files the host's desktop can take.
            return
              All_Of
                (Real_Selection, Not_Trash_View,
                 Require
                   (Files.UI_Types.Is_Offered
                      (Files.Model.Handover.Offers (Model),
                       (case Command is
                           when Set_As_Background_Command => Files.UI_Types.Set_As_Background,
                           when Send_By_Mail_Command      => Files.UI_Types.Send_By_Mail,
                           when Show_On_Map_Command       => Files.UI_Types.Show_On_Map,
                           when others                    => Files.UI_Types.Send_By_Bluetooth))));
         when Rename_Many_Command =>
            --  Several real items, in a folder a rename works in.
            return
              All_Of
                (Ordinary_View,
                 No_Pending_Create,
                 Require
                   (Files.Model.Selection.Selected_Count (Model) > 1 and then Files.Model.Rename.Is_Enabled (Model),
                    Rename_Unavailable_Reason));
         when Toggle_Favorite_Command =>
            --  Favoriting works on the selection when present, otherwise on the
            --  current directory, in an ordinary directory view. A temporary
            --  create row counts as selected but has no real path; do not
            --  mistake it for the empty-selection folder fallback.
            return
              All_Of
                (Ordinary_View,
                 Require (not Files.Model.Selection.Includes_Temporary (Model), Create_Pending_Reason),
                 Require
                   (Files.Model.Selection.Selected_Count (Model) > 0
                  or else Files.Model.Current_Path (Model) /= ""));
         when Restore_From_Trash_Command =>
            --  Offered only in the trash view, where it acts on the selection.
            return All_Of (Require (In_Trash_View (Model)), Real_Selection);
         when Open_Containing_Folder_Command =>
            --  Reveal navigates to a single item's parent directory. It is a
            --  safe no-op when that parent is already the current directory.
            return All_Of (Single_Real_Selection, Not_Trash_View);
         when Open_In_New_Tab_Command | Open_In_New_Window_Command =>
            --  A folder, opened beside this view.
            return
              All_Of
                (Real_Selection, Not_Trash_View, Require (Files.Model.Selection.One_Folder_Selected (Model)));
         when Open_As_Administrator_Command =>
            --  A folder selected, or none and the folder shown; only where
            --  the host can ask for the rights.
            return
              All_Of
                (Require (Files.Model.Can_Elevate (Model)), Not_Trash_View,
                 Require
                   (Files.Model.Selection.One_Folder_Selected (Model)
                    or else (Files.Model.Selection.Selected_Count (Model) = 0
                             and then not Files.Model.Recent.In_Recent_View (Model)
                             and then Files.Model.Current_Path (Model) /= "")));
         when Compare_Selected_Files_Command =>
            --  A comparison is of two files, side by side.
            return
              All_Of
                (Real_Selection, Not_Trash_View, Require (Files.Model.Selection.Two_Files_Selected (Model)));
         when Compare_Folders_Command =>
            return
              All_Of
                (Real_Selection, Not_Trash_View, Require (Files.Model.Selection.Two_Folders_Selected (Model)));
         when Edit_Sound_Details_Command =>
            return
              All_Of
                (Real_Selection, Not_Trash_View, Require (Files.Model.Selection.One_Sound_Selected (Model)));
         when Extract_Text_Command =>
            --  Of files, whatever they hold; folders among them are passed over.
            return All_Of (Real_Selection, Require (Files.Model.Selection.Includes_File (Model)));
         when Print_Preview_Command =>
            --  What a preview shows, one job at a time.
            return Require (Files.Model.Printing.Can_Print (Model));
         when Toggle_Preview_Full_Size_Command =>
            --  Full size is an image preview's.
            return Require (Files.Model.Quick_Look.Shows_Image (Model));
         when Previous_Preview_Page_Command | Next_Preview_Page_Command =>
            --  A document's, unless it is at that end of it.
            return
              Require
                (Files.Model.Quick_Look.Can_Turn (Model, Forward => Command = Next_Preview_Page_Command));
         when Toggle_Play_On_Command | Cycle_Song_Repeat_Command | Toggle_Shuffle_Command =>
            return Require (Files.Model.Playback.Has_Play_On (Model));
         when Toggle_Subtitles_Command =>
            return Require (Files.Model.Playback.Has_Subtitles (Model));
         when Toggle_Slideshow_Command =>
            --  A picture to begin with: the previewed one, the selected one or
            --  the first of the folder's.
            return All_Of (Not_Trash_View, Require (Files.Model.Selection.Next_Picture (Model) > 0));
         when Toggle_Preview_Playback_Command =>
            --  A music file's preview, once it is known to be one that plays.
            return Require (Files.Model.Playback.Can_Play (Model));
         when Toggle_Quick_Look_Command =>
            --  Quick Look previews exactly one real item outside the trash
            --  payload view. Closing an open preview is always allowed, even
            --  after a reload emptied the selection.
            if Files.Model.Quick_Look.Is_Open (Model) then
               return Enabled;
            end if;
            return All_Of (Single_Real_Selection, Not_Trash_View);
      end case;
   end Selection_Status;
