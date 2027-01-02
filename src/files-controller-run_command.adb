with Files.Model.Tabs;
with Files.Model.Selection;
with Files.Quick_Look.Preparation;
with Files.Operations.Archives;
with Files.Operations.Editing;
with Files.Operations.Navigation;
with Files.Operations.Opening;
with Files.Operations.Tree;
with Files.File_System_Types;
with Files.Model.Filtering;
with Files.UI_Types;
with Files.Overlays.Settings_Form;
with Files.Operation_Results;
with Files.Controller.Clipboard_Text;
with Files.Controller.Operation_Commands;
with Files.Model.Clipboard;
with Files.Model.Quick_Look;
with Files.Model.Playback;
with Files.Model.Printing;
separate (Files.Controller)
   function Run_Command
     (Id        : Files.Commands.Non_Settings_Command_Id;
      Model     : in out Files.Model.Window_Model;
      Settings  : Files.Settings.Settings_Model;
      Modifiers : Guikit.Input.Modifier_Set)
      return Controller_Result
   is
      --  Every branch that carries out the command itself says so (Success).
      --  An operation it hands the command to may instead decline without a
      --  reason -- a job is already running, so nothing new starts -- and
      --  that is reported as done too: there is no failure to show.
      Operation : Files.Operation_Results.Operation_Result := Empty_Operation;

      function Settled
        (Result : Files.Operation_Results.Operation_Result) return Files.Operation_Results.Operation_Result is
        (if Result.Status = Files.Operation_Results.Operation_Disabled and then Length (Result.Error_Key) = 0
         then (Result with delta Status => Files.Operation_Results.Operation_Success)
         else Result);

      function Outermost_Paths return Files.Types.String_Vectors.Vector is
        (Files.Model.Selection.Outermost_Paths (Model));

      subtype Operation_Command is Files.Commands.Command_Id
        with Static_Predicate =>
          Operation_Command in Files.Commands.Navigate_Home_Command
            | Files.Commands.Navigate_Parent_Command
            | Files.Commands.Navigate_Trash_Command
            | Files.Commands.Navigate_Recent_Command
            | Files.Commands.Restore_From_Trash_Command
            | Files.Commands.Empty_Trash_Command
            | Files.Commands.Undo_Command
            | Files.Commands.Redo_Command
            | Files.Commands.Navigate_Back_Command
            | Files.Commands.Navigate_Forward_Command
            | Files.Commands.Open_Selected_Items_Command
            | Files.Commands.Delete_Selected_Items_Command
            | Files.Commands.Delete_Selected_Permanently_Command
            | Files.Commands.Duplicate_Selected_Command
            | Files.Commands.Create_Symlink_Command
            | Files.Commands.Create_Hardlink_Command
            | Files.Commands.Open_Terminal_Command
            | Files.Commands.Compress_Zip_Command
            | Files.Commands.Compress_7z_Command
            | Files.Commands.Compress_Zstandard_Command
            | Files.Commands.Compress_Gzip_Command
            | Files.Commands.Compress_Xz_Command
            | Files.Commands.Extract_Archive_Command
            | Files.Commands.Paste_Items_Command
            | Files.Commands.Generate_Thumbnails_Command
            | Files.Commands.Rotate_Left_Command
            | Files.Commands.Rotate_Right_Command
            | Files.Commands.Convert_To_PNG_Command
            | Files.Commands.Convert_To_JPEG_Command
            | Files.Commands.Remove_Picture_Details_Command
            | Files.Commands.Join_PDFs_Command
            | Files.Commands.Search_Recursive_Command
            | Files.Commands.Search_Contents_Command
            | Files.Commands.Refresh_Directory_Command
            | Files.Commands.Eject_Selected_Root_Command
            | Files.Commands.Copy_To_Other_Pane_Command
            | Files.Commands.Move_To_Other_Pane_Command;

      subtype Panel_Command is Files.Commands.Command_Id
        with Static_Predicate =>
          Panel_Command in Files.Commands.Open_With_Command
            | Files.Commands.Own_Command_Id
            | Files.Commands.Copy_Selected_Items_Command
            | Files.Commands.Cut_Selected_Items_Command
            | Files.Commands.Create_File_Command
            | Files.Commands.New_Folder_Command
            | Files.Commands.Select_Drive_Command
            | Files.Commands.Toggle_Folder_Tree_Command
            | Files.Commands.Copy_To_Command
            | Files.Commands.Move_To_Command
            | Files.Commands.Toggle_Quick_Look_Command
            | Files.Commands.Print_Preview_Command
            | Files.Commands.Toggle_Preview_Full_Size_Command
            | Files.Commands.Previous_Preview_Page_Command
            | Files.Commands.Next_Preview_Page_Command
            | Files.Commands.Toggle_Preview_Playback_Command
            | Files.Commands.Toggle_Subtitles_Command
            | Files.Commands.Toggle_Play_On_Command
            | Files.Commands.Cycle_Song_Repeat_Command
            | Files.Commands.Toggle_Shuffle_Command
            | Files.Commands.Toggle_Slideshow_Command
            | Files.Commands.Toggle_Full_Screen_Command
            | Files.Commands.Toggle_Settings_Pane_Command;

      --  The commands an operation carries out, each reporting its own result.
      function Run_Operation (Command : Operation_Command) return Files.Operation_Results.Operation_Result is
         Operation : Files.Operation_Results.Operation_Result := Empty_Operation;
      begin
         case Command is
            when Files.Commands.Navigate_Home_Command =>
               Operation := Files.Operations.Navigation.Navigate_Home (Model, Settings);
            when Files.Commands.Navigate_Parent_Command =>
               Operation := Files.Operations.Navigation.Navigate_Parent (Model, Settings);
            when Files.Commands.Navigate_Trash_Command =>
               Operation := Files.Operations.Navigation.Navigate_Trash (Model, Settings);
            when Files.Commands.Navigate_Recent_Command =>
               Operation := Files.Operations.Navigation.Navigate_Recent (Model, Settings);
            when Files.Commands.Restore_From_Trash_Command =>
               Operation := Operation_Commands.Restore_Selected_From_Trash (Model, Settings);
            when Files.Commands.Empty_Trash_Command =>
               Operation := Operation_Commands.Empty_Trash (Model, Settings);
            when Files.Commands.Copy_To_Other_Pane_Command | Files.Commands.Move_To_Other_Pane_Command =>
               Operation :=
                 Files.Operations.Paste.Begin_Paste_To
                   (Model          => Model,
                    Settings       => Settings,
                    Source_Paths   => Outermost_Paths,
                    Destination    => Files.Model.Tabs.Other_Pane (Model),
                    Mode           =>
                      (if Command = Files.Commands.Move_To_Other_Pane_Command
                       then Files.File_System_Types.Drop_Move else Files.File_System_Types.Drop_Copy),
                    From_Clipboard => False);
            when Files.Commands.Undo_Command =>
               Operation := Operation_Commands.Undo_Last (Model, Settings);
            when Files.Commands.Redo_Command =>
               Operation := Operation_Commands.Redo_Last (Model, Settings);
            when Files.Commands.Navigate_Back_Command =>
               Operation := Files.Operations.Navigation.Navigate_Back (Model, Settings);
            when Files.Commands.Navigate_Forward_Command =>
               Operation := Files.Operations.Navigation.Navigate_Forward (Model, Settings);
            when Files.Commands.Open_Selected_Items_Command =>
               --  Quick Look's Open button: the preview gives way to the item.
               if Files.Model.Quick_Look.Is_Open (Model) then
                  Files.Model.Quick_Look.Close (Model);
               end if;
               Operation := Files.Operations.Opening.Open_Selected (Model, Settings, Modifiers);
            when Files.Commands.Delete_Selected_Items_Command =>
               Operation := Operation_Commands.Delete_Selected (Model, Settings);
            when Files.Commands.Delete_Selected_Permanently_Command =>
               Operation := Operation_Commands.Delete_Selected_Permanently (Model, Settings);
            when Files.Commands.Duplicate_Selected_Command =>
               Operation := Operation_Commands.Duplicate_Selected (Model, Settings);
            when Files.Commands.Create_Symlink_Command =>
               Operation := Files.Operations.Editing.Create_Symlink_Selected (Model, Settings);
            when Files.Commands.Create_Hardlink_Command =>
               Operation := Files.Operations.Editing.Create_Hardlink_Selected (Model, Settings);
            when Files.Commands.Open_Terminal_Command =>
               Operation := Files.Operations.Opening.Open_Terminal (Model);
            when Files.Commands.Compress_Zip_Command =>
               Operation :=
                 Operation_Commands.Compress_Selected
                   (Model, Settings, Files.Operations.Archives.Zip_Archive);
            when Files.Commands.Compress_7z_Command =>
               Operation :=
                 Operation_Commands.Compress_Selected
                   (Model, Settings, Files.Operations.Archives.Seven_Zip_Archive);
            when Files.Commands.Compress_Zstandard_Command =>
               Operation :=
                 Operation_Commands.Compress_Selected
                   (Model, Settings, Files.Operations.Archives.Tar_Zstandard_Archive);
            when Files.Commands.Compress_Gzip_Command =>
               Operation :=
                 Operation_Commands.Compress_Selected
                   (Model, Settings, Files.Operations.Archives.Tar_Gzip_Archive);
            when Files.Commands.Compress_Xz_Command =>
               Operation :=
                 Operation_Commands.Compress_Selected
                   (Model, Settings, Files.Operations.Archives.Tar_Xz_Archive);
            when Files.Commands.Extract_Archive_Command =>
               Operation := Operation_Commands.Extract_Selected (Model, Settings);
            when Files.Commands.Paste_Items_Command =>
               declare
                  use type Files.Model.Clipboard_Mode;
                  Paths : constant Files.Types.String_Vectors.Vector :=
                    Files.Model.Clipboard.Paths (Model);
                  Mode  : constant Files.Model.Clipboard_Mode :=
                    Files.Model.Clipboard.Mode_Of (Model);
                  Drop_Mode : constant Files.File_System_Types.Drop_Import_Mode :=
                    (if Mode = Files.Model.Clipboard_Cut
                     then Files.File_System_Types.Drop_Move
                     else Files.File_System_Types.Drop_Copy);
               begin
                  --  Begin_Paste executes immediately when no destination name
                  --  collides, or arms the conflict dialog when one does. The cut
                  --  clipboard is cleared by the operation once the move actually
                  --  runs (immediately, or after the last conflict is resolved).
                  Operation :=
                    Files.Operations.Paste.Begin_Paste (Model, Settings, Paths, Drop_Mode);
               end;
            when Files.Commands.Generate_Thumbnails_Command =>
               Operation := Operation_Commands.Generate_Thumbnails (Model, Settings);
            when Files.Commands.Convert_To_PNG_Command =>
               Operation := Operation_Commands.Copy_Pictures (Model, Settings, Files.Operations.Editing.To_PNG);
            when Files.Commands.Remove_Picture_Details_Command =>
               Operation := Operation_Commands.Copy_Pictures (Model, Settings, Files.Operations.Editing.No_Details);
            when Files.Commands.Join_PDFs_Command =>
               Operation := Operation_Commands.Join_PDFs (Model, Settings);
            when Files.Commands.Convert_To_JPEG_Command =>
               Operation := Operation_Commands.Copy_Pictures (Model, Settings, Files.Operations.Editing.To_JPEG);
            when Files.Commands.Rotate_Left_Command | Files.Commands.Rotate_Right_Command =>
               Operation :=
                 Operation_Commands.Rotate_Selected
                   (Model, Settings, Clockwise => Id = Files.Commands.Rotate_Right_Command);
            when Files.Commands.Search_Recursive_Command =>
               Operation := Operation_Commands.Run_Search (Model, Settings, Files.UI_Types.Search_Names);
            when Files.Commands.Search_Contents_Command =>
               Operation := Operation_Commands.Run_Search (Model, Settings, Files.UI_Types.Search_Contents);
            when Files.Commands.Refresh_Directory_Command =>
               Operation := Files.Operations.Refresh (Model, Settings);
            when Files.Commands.Eject_Selected_Root_Command =>
               Operation := Files.Operations.Navigation.Eject_Selected_Root (Model);
         end case;
         return Operation;
      end Run_Operation;

      --  The commands that open or close a panel, overlay or edit, or set the
      --  clipboard; each simply succeeds.
      procedure Toggle_Panel (Command : Panel_Command) is
      begin
         case Command is
            when Files.Commands.Own_Command_Id =>
               declare
                  Place : constant Positive :=
                    Files.Commands.Command_Id'Pos (Command)
                    - Files.Commands.Command_Id'Pos (Files.Commands.Own_Command_Id'First) + 1;
               begin
                  if Place <= Settings.Commands.Last_Index then
                     Operation := Run_Own_Line (Model, Settings.Commands (Place));
                  end if;
               end;
            when Files.Commands.Open_With_Command =>
               Files.Operations.Opening.Begin_Open_With (Model);
            when Files.Commands.Copy_Selected_Items_Command =>
               --  In a text or document preview, the text selected there.
               if Files.Model.Quick_Look.Is_Searchable (Model) then
                  Files.Model.Clipboard.Set_System_Request
                    (Model, Files.Model.Quick_Look.Selected_Text (Model, Clipboard_Text.Line_Break));
                  Files.Model.Set_Error (Model, "");
                  return;
               end if;
               Files.Model.Clipboard.Set (Model, Outermost_Paths, Files.Model.Clipboard_Copy);
               Files.Model.Set_Error (Model, "");
            when Files.Commands.Cut_Selected_Items_Command =>
               Files.Model.Clipboard.Set (Model, Outermost_Paths, Files.Model.Clipboard_Cut);
               Files.Model.Set_Error (Model, "");
            when Files.Commands.Create_File_Command =>
               Files.Operations.Editing.Begin_Create_Item (Model, Settings, Folder => False);
            when Files.Commands.New_Folder_Command =>
               Files.Operations.Editing.Begin_Create_Item (Model, Settings, Folder => True);
            when Files.Commands.Select_Drive_Command =>
               if Files.Model.Root_Selector.Is_Open (Model) then
                  Files.Model.Root_Selector.Close (Model);
               else
                  Files.Model.Root_Selector.Open (Model, Files.Operations.Tree.Root_Entries_With_Favorites (Settings));
               end if;
               Files.Model.Set_Error (Model, "");
            when Files.Commands.Toggle_Folder_Tree_Command =>
               if Files.Model.Tree_Panel.Pick_Is_Active (Model) then
                  --  The picker's Cancel: leave the tree as it was before.
                  Files.Model.Tree_Panel.End_Pick (Model);
               elsif Files.Model.Tree_Panel.Is_Open (Model) then
                  Files.Model.Tree_Panel.Close (Model);
               else
                  Files.Operations.Tree.Seed_Tree (Model, Settings);
                  Files.Operations.Tree.Reread_Open_Folders (Model, Settings);
                  Files.Model.Tree_Panel.Open (Model);
               end if;
               Files.Model.Set_Error (Model, "");
            when Files.Commands.Copy_To_Command | Files.Commands.Move_To_Command =>
               --  Capture the current selection, then open the folder tree as a
               --  destination picker seeded with the same roots the toggle uses.
               declare
                  Mode  : constant Files.Model.Tree_Pick_Mode :=
                    (if Command = Files.Commands.Move_To_Command
                     then Files.Model.Pick_Move
                     else Files.Model.Pick_Copy);
               begin
                  Files.Model.Tree_Panel.Begin_Pick
                    (Model, Mode, Outermost_Paths, Files.Model.Current_Path (Model));
                  Files.Operations.Tree.Seed_Tree (Model, Settings);
                  Files.Operations.Tree.Reread_Open_Folders (Model, Settings);
                  Files.Model.Tree_Panel.Open (Model);
                  Files.Model.Set_Error (Model, "");
               end;
            when Files.Commands.Print_Preview_Command =>
               Files.Model.Printing.Open (Model);
            when Files.Commands.Toggle_Preview_Full_Size_Command =>
               Files.Model.Quick_Look.Toggle_Full_Size (Model);
            when Files.Commands.Previous_Preview_Page_Command | Files.Commands.Next_Preview_Page_Command =>
               Files.Model.Quick_Look.Turn_Page
                 (Model, Forward => Command = Files.Commands.Next_Preview_Page_Command);
            when Files.Commands.Toggle_Play_On_Command =>
               Files.Model.Playback.Toggle_Play_On (Model);
            when Files.Commands.Cycle_Song_Repeat_Command =>
               Files.Model.Playback.Cycle_Repeat (Model);
            when Files.Commands.Toggle_Shuffle_Command =>
               Files.Model.Playback.Toggle_Shuffle (Model);
            when Files.Commands.Toggle_Subtitles_Command =>
               Files.Model.Playback.Toggle_Subtitles (Model);
            when Files.Commands.Toggle_Preview_Playback_Command =>
               Files.Model.Playback.Toggle (Model);
            when Files.Commands.Toggle_Slideshow_Command =>
               if Files.Model.Quick_Look.In_Slideshow (Model) then
                  Files.Model.Quick_Look.Set_Slideshow (Model, False);
               else
                  if not Files.Model.Quick_Look.Shows_Image (Model) then
                     Preview_Next_Picture (Model, From_Selected => True);
                  end if;
                  Files.Model.Quick_Look.Set_Slideshow (Model, True);
                  Files.Model.Set_Full_Screen (Model, True);
               end if;
               Files.Model.Set_Error (Model, "");
            when Files.Commands.Toggle_Full_Screen_Command =>
               Files.Model.Set_Full_Screen (Model, not Files.Model.Full_Screen (Model));
            when Files.Commands.Toggle_Quick_Look_Command =>
               --  Toggle the Quick Look overlay. Opening reads the bounded preview
               --  bytes (or classifies the image) so the overlay shows text/image
               --  content rather than the metadata-only pure fallback.
               if Files.Model.Quick_Look.Is_Open (Model) then
                  Files.Model.Quick_Look.Close (Model);
               else
                  Files.Model.Quick_Look.Open
                    (Model, Files.Quick_Look.Preparation.Prepare (Files.Model.Selection.Selected_Item (Model)));
               end if;
               Files.Model.Set_Error (Model, "");
            when Files.Commands.Toggle_Settings_Pane_Command =>
               if Files.Model.Settings_Pane.Is_Open (Model) then
                  Files.Model.Settings_Pane.Close (Model);
               else
                  Files.Overlays.Settings_Form.Begin_Edit (Model, Settings);
               end if;
         end case;
      end Toggle_Panel;
   begin
      case Id is
         when Operation_Command =>
            Operation := Run_Operation (Id);
         when Panel_Command =>
            Toggle_Panel (Id);
            Operation.Status := Files.Operation_Results.Operation_Success;
         when Files.Commands.Open_Containing_Folder_Command =>
            return Reveal_Selected_Item (Model, Settings);
         when Files.Commands.Open_Saved_Search_Command =>
            return Open_Saved_Search (Model, Settings, Files.Model.Tree_Panel.Highlighted_Search (Model));
         when Files.Commands.Find_Duplicates_Command
            | Files.Commands.Find_Empty_Folders_Command
            | Files.Commands.Find_Broken_Links_Command =>
            return Find_Special (Model, Settings, Id);
         when Files.Commands.Compare_Selected_Files_Command =>
            return Compare_Selected_Files (Model);
         when Files.Commands.Extract_Text_Command =>
            return Extract_Text (Model);
         when Files.Commands.Open_As_Administrator_Command =>
            return Open_As_Administrator (Model);
         when Files.Commands.New_Window_Command
            | Files.Commands.New_Tab_Command
            | Files.Commands.Close_Tab_Command
            | Files.Commands.Next_Tab_Command
            | Files.Commands.Previous_Tab_Command
            | Files.Commands.Close_Other_Tabs_Command
            | Files.Commands.Close_Tabs_To_Right_Command
            | Files.Commands.Move_Tab_To_Window_Command
            | Files.Commands.Reopen_Closed_Tab_Command
            | Files.Commands.Open_In_New_Tab_Command
            | Files.Commands.Open_In_New_Window_Command
            | Files.Commands.Toggle_Split_View_Command
            | Files.Commands.Switch_Pane_Command =>
            --  The window layer holds the windows and their tabs: it is
            --  asked, and carries it out on its next pass. A new window or
            --  tab shows this view's folder, or the selected one.
            declare
               Folder : constant String :=
                 (if Id in Files.Commands.Open_In_New_Tab_Command | Files.Commands.Open_In_New_Window_Command
                  then (if Files.Model.Selection.One_Folder_Selected (Model)
                        then To_String (Files.Model.Selection.Selected_Item (Model).Full_Path) else "")
                  else Files.Model.Current_Path (Model));
               Kind : constant Files.Model.Tabs.Request_Kind :=
                 (case Id is
                     when Files.Commands.New_Window_Command
                        | Files.Commands.Open_In_New_Window_Command => Files.Model.Tabs.New_Window,
                     when Files.Commands.New_Tab_Command | Files.Commands.Open_In_New_Tab_Command =>
                       Files.Model.Tabs.New_Tab,
                     when Files.Commands.Close_Tab_Command => Files.Model.Tabs.Close_Tab,
                     when Files.Commands.Next_Tab_Command => Files.Model.Tabs.Next_Tab,
                     when Files.Commands.Close_Other_Tabs_Command => Files.Model.Tabs.Close_Other_Tabs,
                     when Files.Commands.Close_Tabs_To_Right_Command => Files.Model.Tabs.Close_Tabs_Right,
                     when Files.Commands.Move_Tab_To_Window_Command => Files.Model.Tabs.Detach_Tab,
                     when Files.Commands.Reopen_Closed_Tab_Command => Files.Model.Tabs.Reopen_Tab,
                     when Files.Commands.Toggle_Split_View_Command => Files.Model.Tabs.Toggle_Split,
                     when Files.Commands.Switch_Pane_Command => Files.Model.Tabs.Switch_Pane,
                     when others => Files.Model.Tabs.Previous_Tab);
            begin
               if Kind in Files.Model.Tabs.New_Window | Files.Model.Tabs.New_Tab and then Folder = "" then
                  return Make_Result (Controller_Ignored, Id);
               end if;
               Files.Model.Tabs.Ask (Model, (Kind => Kind, Path => To_Unbounded_String (Folder), others => <>));
               return Make_Result (Controller_Command_Executed, Id);
            end;
         when Files.Commands.Open_Selected_Root_Command =>
            if not Files.Model.Root_Selector.Is_Open (Model)
              or else Files.Model.Root_Selector.Selected_Index (Model)
                not in 1 .. Files.Model.Root_Selector.Count (Model)
            then
               return Make_Result (Controller_Ignored);
            end if;
            return Open_Root (Model, Settings, Files.Model.Root_Selector.Selected_Index (Model));
         when Files.Commands.Close_Overlay_Command =>
            return Close_Top_Or_Cancel (Model);
         when Files.Commands.Pure_Command_Id =>
            declare
               Had_Results : constant Boolean := Files.Model.Filtering.Search_Results_Are_Active (Model);
            begin
               Execute_Pure_Command (Id, Model);
               Operation.Status := Files.Operation_Results.Operation_Success;
               --  Clearing the filter ends a search: the folder's own listing
               --  replaces the results, as when the scope chip goes back.
               if Id = Files.Commands.Clear_Filter_Command and then Had_Results then
                  Operation := Files.Operations.Refresh (Model, Settings);
               end if;
            end;
      end case;

      return Make_Result (Controller_Command_Executed, Id, Settled (Operation));
   end Run_Command;
