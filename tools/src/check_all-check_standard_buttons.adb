separate (Check_All)
   procedure Check_Standard_Buttons is
      Frame : constant String := "files-rendering-build_frame_commands";

      function Names (Text, Name : String) return Boolean is
        (Ada.Strings.Fixed.Index (Code_Of (Text), Name) > 0);

      function Draws_Button (Text : String) return Boolean is (Names (Text, "Widgets.Draw_Button"));
      function Offers_Button (Text : String) return Boolean is (Names (Text, "Role_Button"));

      type Name_List is array (Positive range <>) of Unbounded_String;

      --  Who may draw the standard button.
      Drawing : constant Name_List :=
        [To_Unbounded_String (Frame & "-add_text_button.adb"),
         To_Unbounded_String ("files-diff_frames.adb")];

      --  Whose buttons are no text buttons: icons, segments, switches in a
      --  bar, rows and fields. (The folder tree's are Guikit.Menu_Tree's,
      --  which draws the standard one.)
      Offering : constant Name_List :=
        [To_Unbounded_String (Frame & ".adb"),
         To_Unbounded_String (Frame & "-add_text_button.adb"),
         To_Unbounded_String (Frame & "-draw_bottom_bar-draw_free_space.adb"),
         To_Unbounded_String (Frame & "-draw_bottom_bar-draw_info_toggle.adb"),
         To_Unbounded_String (Frame & "-draw_bottom_bar-draw_sort_button.adb"),
         To_Unbounded_String (Frame & "-draw_bottom_bar-draw_status_counts.adb"),
         To_Unbounded_String (Frame & "-draw_zoom_slider.adb"),
         To_Unbounded_String (Frame & "-draw_close_button.adb"),
         To_Unbounded_String (Frame & "-draw_main_view-draw_details_header.adb"),
         To_Unbounded_String (Frame & "-draw_overlay_commands-draw_context_menu.adb"),
         To_Unbounded_String (Frame & "-draw_overlay_commands-draw_paste_conflict.adb"),
         To_Unbounded_String (Frame & "-draw_popups-draw_label_picker.adb"),
         --  Its rows are Guikit.Widgets.Draw_Number_Stepper's.
         To_Unbounded_String (Frame & "-draw_popups-draw_print_dialog.adb"),
         To_Unbounded_String (Frame & "-draw_tab_bar.adb"),
         To_Unbounded_String (Frame & "-draw_toolbar_button.adb"),
         --  Its menus' boxes are Guikit.Dropdown.Draw_Box's.
         To_Unbounded_String (Frame & "-draw_toolbar-draw_search_bar.adb"),
         To_Unbounded_String (Frame & "-draw_toolbar-draw_path_bar.adb"),
         To_Unbounded_String (Frame & "-draw_tree_panel.adb")];

      function Listed (Path : String; List : Name_List) return Boolean is
        (for some Name of List => Ada.Directories.Simple_Name (Path) = To_String (Name));

      Samples : constant Guard_Sample_List :=
        [Sample ("Guikit.Widgets.Draw_Button (Rects, Texts, 0, 0);", Flagged => True),
         Sample ("--  as Widgets.Draw_Button does" & ASCII.LF & "null;", Flagged => False),
         Sample ("Add_Text_Button (X, Y, W, H, Key);", Flagged => False)];
      Offers : constant Guard_Sample_List :=
        [Sample ("Add_Accessibility_Node (Role_Button, X, Y, W, H, Name);", Flagged => True),
         Sample ("Add_Accessibility_Node (Role_List, X, Y, W, H, Name);", Flagged => False)];
   begin
      Require_Tells_Apart
        ("Check_Standard_Buttons", "sample", Samples, Draws_Button'Access,
         Flagged_Is => "a button drawn", Quiet_Is => "none drawn");
      Require_Tells_Apart
        ("Check_Standard_Buttons", "sample", Offers, Offers_Button'Access,
         Flagged_Is => "a button offered", Quiet_Is => "none offered");
      for Item of Src_Files ("*.adb", "Check_Standard_Buttons", Floor => 100) loop
         declare
            Path : constant String := To_String (Item);
            Text : constant String := Src_Text (Path);
         begin
            if Draws_Button (Text) and then not Listed (Path, Drawing) then
               Report (Path & ": draws a text button itself; use Add_Text_Button");
            end if;
            if Offers_Button (Text) and then not Listed (Path, Offering) then
               Report (Path & ": makes a button of its own; use Add_Text_Button");
            end if;
         end;
      end loop;
   end Check_Standard_Buttons;
