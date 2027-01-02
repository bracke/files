with Files.Text_Case;
separate (Files.Rendering.Build_Snapshot_Into)
   --  The overlays, the command states, the roots, the folder tree and the
   --  breadcrumbs.
   procedure Snapshot_Overlays is
      --  Whether the tree's rows were taken anew.
      Taken : Boolean := False;
   begin
      --  The command palette owns its query/selection/results and renders itself
      --  (Guikit.Command_Palette, merged at the window layer); the snapshot only
      --  records that it is open, for overlay hit-testing.
      Snapshot.Command_Palette_Open :=
        Files.Model.Window_Overlay_Shown (Model, Files.UI_Types.Command_Palette_Overlay);
      --  The root selector remains logically open while the palette temporarily
      --  takes focus, but must not be painted underneath it: overlay rectangles
      --  and overlay text are separate GPU passes, so its text would otherwise
      --  bleed through the palette panel.
      Snapshot.Root_Selector_Open :=
        Files.Model.Root_Selector.Is_Open (Model)
        and then not Snapshot.Command_Palette_Open;
      Snapshot.Root_Selected_Index := Files.Model.Root_Selector.Selected_Index (Model);

      Snapshot.Print_Dialog := Files.Model.Printing.Dialog (Model);
      Snapshot.Label_Picker_Open := Files.Model.Label_Picker.Is_Open (Model);
      Snapshot.Label_Picker_Highlight := Files.Model.Label_Picker.Highlight (Model);
      if Files.Model.Quick_Look.Is_Open (Model) then
         declare
            Content : constant Files.Quick_Look.Quick_Look_Content :=
              Files.Model.Quick_Look.Content_Of (Model);
            Item    : constant Files.Items.Directory_Item :=
              Files.Model.Selection.Selected_Item (Model);
         begin
            Snapshot.Quick_Look :=
              (Open           => True,
               Kind           => Content.Kind,
               Name           => Content.Name,
               Filetype       => Content.Filetype,
               Icon           =>
                 Files.File_Types.Resolve_Icon
                   (Item.Kind, To_String (Content.Filetype), To_String (Content.Icon_Id)),
               Size_Available => Content.Size_Available,
               Size           => Content.Size,
               Text_Lines     => Content.Text_Lines,
               First_Line     => Content.First_Line,
               Text_Truncated => Content.Text_Truncated,
               Text_Scroll    => Files.Model.Quick_Look.Scroll_Lines (Model),
               Full_Screen    => Files.Model.Full_Screen (Model),
               Searchable     => Files.Model.Quick_Look.Is_Searchable (Model),
               Search_Text    => To_Unbounded_String (Files.Model.Quick_Look.Search_Text (Model)),
               Search_Pattern => Files.Model.Quick_Look.Searches_Pattern (Model),
               Matches        => Files.Model.Quick_Look.Matches (Model),
               Current_Match  => Files.Model.Quick_Look.Current_Match (Model),
               Search_Goes_On => Files.Model.Quick_Look.Search_Goes_On (Model),
               Selected       => Files.Model.Quick_Look.Selected_Lines (Model),
               Page           => (if Files.Model.Quick_Look.Shows_Pages (Model) then Content.Page else 0),
               Page_Count     => (if Files.Model.Quick_Look.Shows_Pages (Model) then Content.Page_Count else 0),
               Drawn_To_Size  => Content.Image_Page > 0 and then Files.Model.Quick_Look.Wanted_Page (Model).Page = 0,
               Zoom_Shown     => Files.Model.Quick_Look.Shown_Zoom (Model),
               Text_Zoom      => Files.Model.Quick_Look.Text_Zoom (Model),
               Can_Turn_Back  => Files.Model.Quick_Look.Can_Turn (Model, Forward => False),
               Can_Turn_On    => Files.Model.Quick_Look.Can_Turn (Model, Forward => True),
               Numbered       => Content.Holds in Files.File_System_Types.No_Text,
               Printable      => Files.Model.Printing.Can_Print (Model),
               Print_Failed   => Files.Model.Printing.Has_Failed (Model),
               Extent         => Files.Rendering.Labels.Preview_Extent (Content),
               Film_Width     => Files.Model.Playback.Film_Width (Model),
               Film_Height    => Files.Model.Playback.Film_Height (Model),
               Sound          =>
                 (Shown    => Files.Model.Playback.Is_Shown (Model),
                  Can_Play => Files.Model.Playback.Can_Play (Model),
                  Playing  => Files.Model.Playback.Is_Playing (Model),
                  Position => Files.Model.Playback.Position (Model),
                  Length   => Files.Model.Playback.Length (Model),
                  Volume   => Files.Model.Playback.Volume (Model),
                  Switch    =>
                    (if Files.Model.Playback.Has_Subtitles (Model) then Files.Sound_Types.Subtitles_Switch
                     elsif Files.Model.Playback.Has_Play_On (Model) then Files.Sound_Types.Play_On_Switch
                     else Files.Sound_Types.No_Switch),
                  Switch_On =>
                    Files.Model.Playback.Shows_Subtitles (Model) or else Files.Model.Playback.Plays_On (Model),
                  Repeats  => Files.Model.Playback.Repeats (Model),
                  Shuffles => Files.Model.Playback.Shuffles (Model),
                  Message  =>
                    (if Files.Model.Playback.Message_Key (Model) = "" then Null_Unbounded_String
                     else To_Unbounded_String
                       (Files.Localization.Text (Files.Model.Playback.Message_Key (Model))))),
               others         => <>);
            if Files.Model.Printing.Message_Key (Model) /= "" then
               Snapshot.Quick_Look.Print_Message :=
                 To_Unbounded_String
                   (Files.Localization.Text
                      (Files.Model.Printing.Message_Key (Model), "printer",
                       Files.Model.Printing.Message_Printer (Model)));
            end if;
            --  Prefer the original image decoded at preview resolution; fall
            --  back to the item's small thumbnail when decoding was unavailable.
            if Content.Kind = Files.Quick_Look.Image_Content then
               Snapshot.Quick_Look.Full_Size := Files.Model.Quick_Look.Full_Size (Model);
            end if;
            if Files.Model.Quick_Look.Zoomed_In (Model)
              or else (Content.Kind = Files.Quick_Look.Image_Content
              and then Complete_RGBA_Image
                (Content.Image_Width, Content.Image_Height,
                 Ada.Containers.Count_Type (Guikit.Shared_Bytes.Length (Content.Image_Pixels))))
            then
               Snapshot.Quick_Look.Zoom := Files.Model.Quick_Look.Zoom (Model);
               Snapshot.Quick_Look.Full_Width := Files.Model.Quick_Look.Full_Width (Model);
               Snapshot.Quick_Look.Full_Height := Files.Model.Quick_Look.Full_Height (Model);
               Snapshot.Quick_Look.Scroll_X := Files.Model.Quick_Look.Scroll_X (Model);
               Snapshot.Quick_Look.Scroll_Y := Files.Model.Quick_Look.Scroll_Y (Model);
               if Files.Model.Quick_Look.Zoomed_In (Model) then
                  Snapshot.Quick_Look.Image_Width  := Files.Model.Quick_Look.View_Width (Model);
                  Snapshot.Quick_Look.Image_Height := Files.Model.Quick_Look.View_Height (Model);
                  Snapshot.Quick_Look.Image_Pixels := Files.Model.Quick_Look.View_Pixels (Model);
               else
                  Snapshot.Quick_Look.Image_Width  := Content.Image_Width;
                  Snapshot.Quick_Look.Image_Height := Content.Image_Height;
                  Snapshot.Quick_Look.Image_Pixels := Content.Image_Pixels;
               end if;
            elsif Content.Kind = Files.Quick_Look.Image_Content
              and then Content.Image_Page = 0
              and then Item.Thumbnail_Available
            then
               Snapshot.Quick_Look.Image_Width  := Item.Thumbnail_Width;
               Snapshot.Quick_Look.Image_Height := Item.Thumbnail_Height;
               Snapshot.Quick_Look.Image_Pixels := Item.Thumbnail_Pixels;
               Snapshot.Quick_Look.Image_Stands_In := True;
            end if;
         end;
      end if;

      for Id in Files.Commands.Registered_Command_Id loop
         Snapshot.Command_Enabled (Id) := Files.Commands.Status.Is_Enabled (Id, Model);
      end loop;

      for Index in 1 .. Files.Model.Root_Selector.Count (Model) loop
         declare
            use type Files.File_System_Types.Root_Kind;
            Root : constant Files.File_System_Types.Root_Entry := Files.Model.Root_Selector.Entry_At (Model, Index);
         begin
            Snapshot.Roots.Append
              (Root_Row'
                 (Path  => To_Unbounded_String (Files.Model.Root_Selector.Path (Model, Index)),
                  Label =>
                    (if Root.Kind = Files.File_System_Types.Root_Favorite and then Length (Root.Name) > 0
                     then Root.Name
                     else To_Unbounded_String (Files.Root_Labels.Display_Label (Root))),
                  Is_Favorite => Root.Kind = Files.File_System_Types.Root_Favorite,
                  Is_Search   => Root.Kind = Files.File_System_Types.Root_Search,
                  --  A favorite file has its own kind's icon, as in a listing.
                  Icon  =>
                    (if Root.Is_File
                     then Files.File_Types.Resolve_Icon
                            (Files.Types.Regular_File_Item,
                             Files.File_Types.Detect_Filetype
                               (Files.File_Types.Default_Classification, Files.Types.Regular_File_Item,
                                To_String (Root.Name)),
                             "")
                     else Files.File_Types.Folder_Icon)));
         end;
      end loop;

      Snapshot.Tree_Panel_Open := Files.Model.Tree_Panel.Is_Open (Model);
      Snapshot.Tree_Panel_Scroll_Rows :=
        Files.Model.Tree_Panel.Scroll_Rows (Model);
      Snapshot.Tree_Pick_Active := Files.Model.Tree_Panel.Pick_Is_Active (Model);
      --  Rows only for a tree on screen: a closed one is not walked on every
      --  keystroke's rebuild.
      if Snapshot.Tree_Panel_Open or else Snapshot.Tree_Pick_Active then
         --  Taken again only when the tree changed: copying a large
         --  expanded tree on every keystroke's build was milliseconds.
         if Snapshot.Tree_Rows_Revision /= Files.Model.Tree_Panel.Rows_Revision (Model)
           or else Snapshot.Tree_Rows_Revision = 0
         then
            Snapshot.Tree_Rows := Files.Model.Tree_Panel.Visible_Rows (Model);
            Snapshot.Tree_Rows_Revision := Files.Model.Tree_Panel.Rows_Revision (Model);
            Taken := True;
         end if;
         --  The favorites among them, by the rule the listing's rows go by.
         if Taken or else not Keep_Rows or else Path_References_Changed then
            declare
               Paths : constant Files.Settings.Path_References.Path_Index :=
                 Files.Settings.Path_References.Index_Paths (Settings, Files.Text_Case.Ask_Each_Path);
            begin
               for Row of Snapshot.Tree_Rows loop
                  Row.Is_Favorite := Files.Settings.Path_References.Is_Favorite (Paths, To_String (Row.Path));
               end loop;
            end;
         end if;
      else
         Snapshot.Tree_Rows.Clear;
         Snapshot.Tree_Rows_Revision := 0;
      end if;
      Snapshot.Tree_Pick_Moving :=
        Files.Model.Tree_Panel.Pick_Mode_Of (Model) = Files.Model.Pick_Move;
      Snapshot.Tree_Pick_Target := To_Unbounded_String (Files.Model.Tree_Panel.Pick_Target (Model));
      Snapshot.Tree_Keyboard_Active := Files.Model.Tree_Panel.Has_Keyboard (Model);
      Snapshot.Tree_Cursor := To_Unbounded_String (Files.Model.Tree_Panel.Cursor (Model));
      Snapshot.Breadcrumb_Segments :=
        Files.Breadcrumbs.Segments (Files.Model.Current_Path (Model));
   end Snapshot_Overlays;
