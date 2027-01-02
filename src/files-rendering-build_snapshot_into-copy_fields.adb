with Files.Model.Handover;
with Files.Model.Expansion;
with Files.Model.Recent;
with Files.Model.Settings_Pane;
with Files.Model.Info_Pane;
with Files.Model.Field_Selection;
with Files.Model.Filtering;
with Files.Model.Creation;
with Files.Model.Jobs;
with Files.File_System_Types;
with Files.Settings.Path_References;
separate (Files.Rendering.Build_Snapshot_Into)
   --  The header, status and pane fields: copied straight from the model
   --  and the settings.
   procedure Copy_Fields is
      use type Files.UI_Types.Search_Scope;
   begin
      Snapshot.Current_Path := To_Unbounded_String (Files.Model.Current_Path (Model));
      Snapshot.Current_Path_Is_Favorite :=
        Files.Settings.Path_References.Is_Favorite (Settings, Files.Model.Current_Path (Model));
      Snapshot.In_Recent_View := Files.Model.Recent.In_Recent_View (Model);
      Snapshot.In_Trash_View := Files.Model.Current_Is_Trash (Model);
      Snapshot.Two_Files_Selected := Files.Model.Selection.Two_Files_Selected (Model);
      Snapshot.One_Folder_Selected := Files.Model.Selection.One_Folder_Selected (Model);
      Snapshot.Several_Selected := Files.Model.Selection.Selected_Count (Model) > 1;
      Snapshot.One_File_Selected := Files.Model.Selection.One_File_Selected (Model);
      Snapshot.Pictures_Selected := Files.Model.Selection.Includes_Turnable_Picture (Model);
      Snapshot.Two_Folders_Selected := Files.Model.Selection.Two_Folders_Selected (Model);
      Snapshot.PDFs_Selected := Files.Model.Selection.Several_PDFs_Selected (Model);
      Snapshot.PDF_Selected := Files.Model.Selection.One_PDF_Selected (Model);
      Snapshot.Sound_Selected := Files.Model.Selection.One_Sound_Selected (Model);
      Snapshot.Can_Elevate := Files.Model.Can_Elevate (Model);
      Snapshot.Handover := Files.Model.Handover.Offers (Model);
      Snapshot.Split_View := Files.Model.Is_Split (Model);
      Snapshot.Tab_Names := Files.Model.Tab_Names (Model);
      Snapshot.Tab_Paths := Files.Model.Tab_Paths (Model);
      Snapshot.First_Tab := Files.Model.First_Tab (Model);
      Snapshot.Active_Tab := Files.Model.Active_Tab (Model);
      Snapshot.Tab_Drag_Target := Files.Model.Tab_Drag_Target (Model);
      Snapshot.Tab_Drag_Joins := Files.Model.Tab_Drag_Joins (Model);
      Snapshot.Tab_Drag_Window := Files.Model.Tab_Drag_Window (Model);
      Snapshot.View_Mode := Files.Model.View_Mode_Of (Model);
      Snapshot.Icon_Zoom := Settings.Icon_Zoom (Snapshot.View_Mode);
      Snapshot.Folders_Open_In_Place := Files.Model.Expansion.Allowed (Model);
      Snapshot.Sort_Field := Files.Model.Sort_Field_Of (Model);
      Snapshot.Sort_Ascending := Files.Model.Sort_Is_Ascending (Model);
      Snapshot.Sort_Menu_Open := Files.Model.Sort_Menu.Is_Open (Model);
      Snapshot.Sort_Menu_Highlight := Files.Model.Sort_Menu.Highlight (Model);
      Snapshot.Show_Extensions := Settings.Show_File_Extensions;
      Snapshot.Show_Used_Space := Settings.Show_Used_Space;
      Snapshot.Show_Space_Bar := Settings.Show_Space_Bar;
      Snapshot.Show_Item_Totals :=
        Files.Model.Listing_Totals.Space_Is_Shown (Model)
        or else (Settings.Show_Item_Totals
        and then Files.Preference_Types."/=" (Files.Model.View_Mode_Of (Model), Files.Preference_Types.Large_Icons));
      Snapshot.Space_Shown := Files.Model.Listing_Totals.Space_Is_Shown (Model);
      Snapshot.Detail_Columns_Visible := Settings.Column_Visible;
      Snapshot.Detail_Column_Widths := Settings.Column_Widths;
      --  A size with its share of the space beside it has to fit.
      if Files.Model.Listing_Totals.Space_Is_Shown (Model) then
         Snapshot.Detail_Column_Widths (Files.Preference_Types.Size_Column) :=
           Natural'Max (Settings.Column_Widths (Files.Preference_Types.Size_Column),
                        Files.Preference_Types.Share_Column_Width);
      end if;
      Snapshot.Detail_Column_Order := Settings.Column_Order;
      Snapshot.Group_By := Settings.Group_By;
      Snapshot.Item_Count := Files.Model.Item_Count (Model);
      Snapshot.Visible_Count := Files.Model.Visible_Count (Model);
      Snapshot.Hidden_Count := Files.Model.Hidden_Item_Count (Model);
      Snapshot.Selected_Count := Files.Model.Selection.Selected_Count (Model);
      Snapshot.Primary_Selected_Visible_Index :=
        Files.Model.Selection.Selected_Index (Model);
      Snapshot.Cursor_Visible_Index :=
        (if Files.Model.Selection.Cursor_Is_Detached (Model) then Files.Model.Selection.Keyboard_Cursor (Model)
         else 0);
      declare
         --  Sampled by the window layer (see Volume_Space_Is_Current); unknown
         --  until it has been, so a bogus zero is never shown as a known value.
         Space : constant Files.File_System_Types.Volume_Space := Files.Model.Status_Samples.Volume_Space_Of (Model);
      begin
         Snapshot.Free_Space_Known := Space.Known;
         Snapshot.Free_Space_Bytes := Space.Free_Bytes;
         Snapshot.Total_Space_Bytes := Space.Total_Bytes;
      end;
      Snapshot.Filter_Text := To_Unbounded_String (Files.Model.Filtering.Filter_Text (Model));
      Snapshot.Search_Scope := Files.Model.Filtering.Search_Scope_Of (Model);
      Snapshot.Search_Results_Active := Files.Model.Filtering.Search_Results_Are_Active (Model);
      Snapshot.Searching := Files.Model.Filtering.Search_Is_Running (Model);
      Snapshot.Search_Is_Narrowed := Files.Model.Filtering.Is_Narrowed (Model);
      Snapshot.Search_Bar_Open := Files.Model.Search_Bar.Is_Open (Model);
      Snapshot.Search_Choices := Files.Model.Filtering.Choices_Of (Model);
      Snapshot.Search_Has_Keyboard := Files.Model.Search_Bar.Has_Keyboard (Model);
      Snapshot.Search_Focused := Files.Model.Search_Bar.Focused (Model);
      Snapshot.Search_Menu_Open := Files.Model.Search_Bar.Menu_Is_Open (Model);
      Snapshot.Search_Menu := Files.Model.Search_Bar.Menu_Of (Model);
      Snapshot.Search_Menu_Highlight := Files.Model.Search_Bar.Highlight (Model);
      Snapshot.Filter_Finds_Nothing :=
        Length (Snapshot.Filter_Text) > 0
        and then
          (Files.Model.Filtering.Has_Bad_Pattern (Model)
           or else
             (Snapshot.Visible_Count = 0
              and then not Snapshot.Searching
              and then (if Snapshot.Search_Results_Active
                  then Files.Model.Filtering.Search_Query (Model) = Files.Model.Filtering.Query (Model)
                  else Snapshot.Search_Scope = Files.UI_Types.Filter_Here and then Snapshot.Item_Count > 0)));
      Snapshot.Last_Error_Key := To_Unbounded_String (Files.Model.Last_Error_Key (Model));
      Snapshot.Last_Error_Text :=
        (if Length (Snapshot.Last_Error_Key) = 0 then Null_Unbounded_String
         elsif Files.Model.Last_Error_Path (Model) = ""
         then To_Unbounded_String (Files.Localization.Text (To_String (Snapshot.Last_Error_Key)))
         else To_Unbounded_String
             (Files.Localization.Text
                (To_String (Snapshot.Last_Error_Key), "path", Files.Model.Last_Error_Path (Model))));
      if Length (Snapshot.Last_Error_Key) > 0 and then Files.Model.Last_Error_Notice (Model) /= "" then
         --  A second message the failure carries (Files.Model.Set_Error_Notice).
         Append (Snapshot.Last_Error_Text, " " & Files.Localization.Text (Files.Model.Last_Error_Notice (Model)));
      end if;
      Snapshot.Launch_Text :=
        (if not Files.Model.Launch_Is_Noted (Model) then Null_Unbounded_String
         elsif Files.Model.Launch_Name (Model) = ""
         then To_Unbounded_String (Files.Localization.Text ("status.starting"))
         else To_Unbounded_String
             (Files.Localization.Text ("status.opening", "name", Files.Model.Launch_Name (Model))));
      Snapshot.Focus := Files.Model.Focus (Model);
      --  The caret, and what is selected, of a field the frame draws: the
      --  palette's and the settings pane's are drawn by their overlays, and
      --  a palette keystroke must not make the snapshot differ (it leaves
      --  the model's revision, Files.Model.Overlay_Revision).
      Snapshot.Text_Cursor_Position :=
        (if Snapshot.Focus in Files.UI_Types.Focus_Command_Palette | Files.UI_Types.Focus_Settings_Input
                              | Files.UI_Types.Focus_Regexp_Helper
         then 0
         else Files.Model.Text_Cursor_Position (Model));
      Snapshot.Text_Selected_From := 0;
      Snapshot.Text_Selected_To := 0;
      if Files.Model.Field_Selection.Is_Offered (Model)
        and then Snapshot.Focus not in Files.UI_Types.Focus_Command_Palette | Files.UI_Types.Focus_Settings_Input
                              | Files.UI_Types.Focus_Regexp_Helper
      then
         Files.Model.Field_Selection.Selected_Range (Model, Snapshot.Text_Selected_From, Snapshot.Text_Selected_To);
      end if;
      Snapshot.Path_Input_Text := To_Unbounded_String (Files.Model.Path_Input_Text (Model));
      Snapshot.Path_Input_Valid := Files.Model.Path_Input_Is_Valid (Model);
      Snapshot.Path_Input_Error_Key := To_Unbounded_String (Files.Model.Path_Input_Error_Key (Model));
      Snapshot.Rename_Active := Files.Model.Rename.Is_Active (Model);
      Snapshot.Temporary_Item_Active := Files.Model.Creation.Temporary_Item_Is_Active (Model);
      Snapshot.Temporary_Item_Name := To_Unbounded_String (Files.Model.Creation.Temporary_Item_Name (Model));
      Snapshot.Info_Pane_Open := Files.Model.Info_Pane.Info_Pane_Is_Open (Model);
      Snapshot.Settings_Window := Files.Model.Settings_Pane.Is_Window (Model);
      Snapshot.Preview_Window := Files.Model.Quick_Look.Is_Window (Model);
      --  As the window layer draws it (Window_Overlay_Shown): not under the
      --  palette or a paste dialog, so the frame does not leave a hole for it.
      Snapshot.Regexp_Helper_Open :=
        Files.Model.Window_Overlay_Shown (Model, Files.UI_Types.Regexp_Helper_Overlay);
      Snapshot.Settings_Pane_Open :=
        Files.Model.Window_Overlay_Shown (Model, Files.UI_Types.Settings_Pane_Overlay);
      Snapshot.Icon_Theme := Settings.Icon_Theme;
      Snapshot.Info_Pane_Scroll_Lines := Files.Model.Info_Pane.Info_Pane_Scroll_Lines (Model);
      Snapshot.Main_View_Scroll_Lines := Files.Model.Main_View_Scroll_Lines (Model);
      Snapshot.Own_Commands.Clear;
      for Item of Settings.Commands loop
         Snapshot.Own_Commands.Append (Item.Name);
      end loop;
      Snapshot.Context_Menu_Open := Files.Model.Context_Menu.Is_Open (Model);
      Snapshot.Context_Menu_Highlight := Files.Model.Context_Menu.Highlight (Model);
      Snapshot.Context_Menu_X := Files.Model.Context_Menu.X (Model);
      Snapshot.Context_Menu_Y := Files.Model.Context_Menu.Y (Model);
      Snapshot.Context_Menu_Target := Files.Model.Context_Menu.Target_Of (Model);
      Snapshot.Paste_Conflict_Open := Files.Model.Pasting.Conflict_Is_Active (Model);
      Snapshot.Paste_Conflict_Name := To_Unbounded_String (Files.Model.Pasting.Conflict_Name (Model));
      Snapshot.Paste_Conflict_Apply_All := Files.Model.Pasting.Conflict_Apply_All (Model);
      declare
         Progress : constant Files.Model.Jobs.Foreground_Progress := Files.Model.Jobs.Foreground_Progress_Of (Model);
      begin
         Snapshot.Paste_Progress :=
           (Open            => Files.Model.Jobs.Foreground_Job_Is_Active (Model),
            Done            => Progress.Done,
            Total           => Progress.Total,
            Name            => Progress.Name,
            Moving          => Progress.Moving,
            Checked         =>
              Settings.Check_Copies and then Files.Model.Jobs.Foreground_Job_Is_Active (Model)
              and then Length (Progress.Label_Key) = 0,
            Operation_Label => Progress.Label_Key,
            Paused          => Progress.Paused,
            Waiting         => Progress.Waiting,
            Copied          => Progress.Copied,
            Bytes_Total     => Progress.Bytes_Total,
            Bytes_A_Second  => Progress.Bytes_A_Second);
      end;
      Snapshot.Syntax_Theme :=
        (case Settings.Syntax_Theme is
            when Files.Settings.Same_As_Theme   => Guikit.Draw.Application_Colors,
            when Files.Settings.Solarized_Dark  => Guikit.Draw.Solarized_Dark,
            when Files.Settings.Solarized_Light => Guikit.Draw.Solarized_Light,
            when Files.Settings.Monokai         => Guikit.Draw.Monokai,
            when Files.Settings.Github_Dark     => Guikit.Draw.Github_Dark,
            when Files.Settings.Github_Light    => Guikit.Draw.Github_Light);
      Snapshot.Theme_Palette :=
        (case Settings.Theme is
            when Files.Settings.Theme_Dark          => Guikit.Draw.Theme_Dark,
            when Files.Settings.Theme_Light         => Guikit.Draw.Theme_Light,
            when Files.Settings.Theme_High_Contrast => Guikit.Draw.Theme_High_Contrast);
   end Copy_Fields;
