with Ada.Strings.Fixed;
with Ada.Calendar;
with Files.File_Types;
with Files.Filter_Terms;
with Files.Preference_Types;
with Ada.Containers.Hashed_Sets;
with Ada.Strings.Unbounded.Hash;
with Ada.Unchecked_Deallocation;
with Files.Item_Lists;
with Files.UI_Types;

with Files.Grouping;
with Files.Settings.Path_References;
with Files.Text_Case;

package body Files.Model.Support is

   use Ada.Strings.Unbounded;
   use type Files.Preference_Types.Color_Label;
   use type Files.UI_Types.Focus_Target;
   use type Files.Preference_Types.Group_Mode;

   procedure Invalidate_Visible (Model : in out Window_Model) is
   begin
      Model.Visible_Cache_Valid := False;
   end Invalidate_Visible;

   function Shown_Folding (Model : Window_Model) return Files.Text_Case.Path_Folding is
     (if Length (Model.Name_Folding.Path) > 0 and then Model.Name_Folding.Path = Model.Current_Path_Value
      then Model.Name_Folding.Folding
      else Files.Text_Case.Ask_Each_Path);

   procedure Reset_Search (Model : in out Window_Model) is
   begin
      Model.Search_Choices.Place := Files.Filter_Terms.This_Folder;
      Model.Search_Choices.In_Contents := False;
      Model.Search_Results_Active := False;
      Model.Results_Hide_Hidden := False;
      Model.Search_Query := Null_Unbounded_String;
      if Model.Search_Running then
         --  Nothing is left to add to: its helper is stopped by its last
         --  handle going (Files.Jobs.Process).
         Model.Refresh_Job := Released_Process;
         Model.Search_Running := False;
      end if;
      Model.Search_Stopped := False;
      Model.Search_Looked_At := 0;
      Model.Search_Kept.Clear;
      Invalidate_Visible (Model);
   end Reset_Search;

   procedure Reset_Filter (Model : in out Window_Model) is
   begin
      Model.Filter := (others => <>);
      Model.Search_Choices := (others => <>);
      Model.Filter_Label := (others => <>);
      Model.Filter_Terms_Value := (others => <>);
      Invalidate_Visible (Model);
   end Reset_Filter;

   --  The visible-row map, built when it was invalidated. The model is read
   --  as a constant by the lookups; the map is a cache of what it holds, so
   --  it is filled in through an unrestricted view (GNAT), as no reader can
   --  tell.
   procedure Ensure_Visible_Map (Model : Window_Model) is
      type Model_Access is access all Window_Model;
      Cache  : constant Model_Access := Model'Unrestricted_Access;
      Seen   : Natural := 0;
      --  What is asked of the items: names (words, an expression), and terms
      --  (size>10M, type:image) with the time ages are taken at.
      Filter     : Files.Filter_Terms.Terms renames Model.Filter_Terms_Value;
      With_Names : constant Boolean :=
        Filter.Bad_Pattern or else not Filter.Words.Is_Empty or else not Filter.Pattern.Is_Empty;
      With_Terms : constant Boolean := Files.Filter_Terms.Has_Terms (Filter);
      --  A label asked for counts once it is known which paths have it.
      With_Label : constant Boolean := Length (Filter.Label) > 0 and then Model.Filter_Label.Known;
      With_Note  : constant Boolean := Length (Filter.Note) > 0 and then Model.Filter_Label.Known;
      Now        : constant Ada.Calendar.Time := (if With_Terms then Ada.Calendar.Clock else Files.Types.Unknown_Time);

      function Passes_Terms (Item : Files.Items.Directory_Item) return Boolean is
        (Files.Filter_Terms.Passes
           (Filter,
            Files.File_Types.Filter_Type_Of
              (Files.Types."=" (Item.Kind, Files.Types.Directory_Item), To_String (Item.Filetype)),
            Item.Size_Available, Item.Size, Item.Modified_Available, Item.Modified_Time, Now)
         and then Files.Filter_Terms.Passes_Place (Filter, To_String (Item.Full_Path))
         and then
           (not With_Label
            or else (Model.Filter_Label.Label /= Files.Preference_Types.No_Label
                     and then Files.Settings.Path_References.Label_Of
                       (Model.Filter_Label.Index, To_String (Item.Full_Path)) = Model.Filter_Label.Label))
         and then
           (not With_Note
            or else Ada.Strings.Fixed.Index
              (Files.Text_Case.Fold_Case
                 (Files.Settings.Path_References.Note_Of (Model.Filter_Label.Index, To_String (Item.Full_Path))),
               To_String (Filter.Note)) > 0));

      --  Whether the item at Index passes the query. An ASCII name matches
      --  in place; any other is folded once and kept with the name it was
      --  folded from, so the next keystroke reads it back.
      function Passes (Position : Positive; Item : Files.Items.Directory_Item) return Boolean is
         Name : constant String := To_String (Item.Name);
      begin
         if Files.Text_Case.Is_Ascii (Name) then
            return Files.Filter_Terms.Matches_Name (Filter, Name, Name);
         end if;
         if Natural (Cache.Folded_Names.Length) < Position then
            Cache.Folded_Names.Set_Length (Model.Items.Length);
         end if;
         declare
            Kept : Folded_Name renames Cache.Folded_Names (Position);
         begin
            if Kept.Name /= Item.Name or else Length (Kept.Folded) = 0 then
               Kept := (Name => Item.Name, Folded => To_Unbounded_String (Files.Text_Case.Fold_Case (Name)));
            end if;
            return Files.Filter_Terms.Matches_Name (Filter, Name, To_String (Kept.Folded));
         end;
      end Passes;

      function Visible (Position : Positive; Item : Files.Items.Directory_Item) return Boolean is
      begin
         --  Search results show every match, but for hidden ones while the
         --  hidden-files setting hides them.
         if Model.Search_Results_Active then
            return not (Model.Results_Hide_Hidden and then Item.Hidden);
         end if;
         --  No filter (the common case): no copy of it, nor of the name.
         return (not With_Names or else Passes (Position, Item))
           and then (not With_Terms or else Passes_Terms (Item));
      end Visible;
   begin
      if Model.Visible_Cache_Valid then
         return;
      end if;
      Cache.Visible_Generation := Bumped (Model.Visible_Generation);
      Cache.Visible_Items.Clear;
      Cache.Item_Visible_Rows.Clear;
      Cache.Item_Visible_Rows.Reserve_Capacity (Model.Items.Length);
      Cache.Hidden_Items := 0;
      for Index in Model.Items.First_Index .. Model.Items.Last_Index loop
         declare
            Item : Files.Items.Directory_Item renames Model.Items (Index);
         begin
            if Item.Hidden or else (Length (Item.Name) > 0 and then Element (Item.Name, 1) = '.') then
               Cache.Hidden_Items := Cache.Hidden_Items + 1;
            end if;
            if Visible (Index, Item) then
               Seen := Seen + 1;
               Cache.Visible_Items.Append (Index);
               Cache.Item_Visible_Rows.Append (Seen);
            else
               Cache.Item_Visible_Rows.Append (0);
            end if;
         end;
      end loop;
      Cache.Visible_Cache_Valid := True;
   end Ensure_Visible_Map;

   procedure Touch (Model : in out Window_Model) is
   begin
      Model.Revision_Value := Bumped (Model.Revision_Value);
      Model.Rows_Revision_Value := Bumped (Model.Rows_Revision_Value);
   end Touch;

   procedure Touch_Rename (Model : in out Window_Model) is
   begin
      Model.Revision_Value := Bumped (Model.Revision_Value);
      Model.Rename_Revision_Value := Bumped (Model.Rename_Revision_Value);
   end Touch_Rename;

   procedure Touch_Selection (Model : in out Window_Model) is
   begin
      Model.Revision_Value := Bumped (Model.Revision_Value);
      Model.Selection_Revision_Value := Bumped (Model.Selection_Revision_Value);
      --  The keyboard cursor is the selection's again.
      Model.Cursor_Item := 0;
      Model.Cursor_Path := Null_Unbounded_String;
   end Touch_Selection;

   procedure Touch_Header (Model : in out Window_Model) is
   begin
      Model.Revision_Value := Bumped (Model.Revision_Value);
   end Touch_Header;

   procedure Touch_Info (Model : in out Window_Model) is
   begin
      Model.Revision_Value := Bumped (Model.Revision_Value);
      Model.Info_Revision_Value := Bumped (Model.Info_Revision_Value);
   end Touch_Info;

   procedure Touch_Listing (Model : in out Window_Model) is
   begin
      Model.Listing_Revision_Value := Bumped (Model.Listing_Revision_Value);
   end Touch_Listing;

   procedure Touch_Scroll (Model : in out Window_Model) is
   begin
      Model.Scroll_Revision_Value := Bumped (Model.Scroll_Revision_Value);
   end Touch_Scroll;

   procedure Touch_Overlay (Model : in out Window_Model) is
   begin
      Model.Overlay_Revision_Value := Bumped (Model.Overlay_Revision_Value);
   end Touch_Overlay;

   procedure Note_Folder_Sizes (Model : in out Window_Model) is
   begin
      Touch_Header (Model);
      Model.Folder_Sizes_Revision := Bumped (Model.Folder_Sizes_Revision);
   end Note_Folder_Sizes;

   procedure Reset_Quick_Look
     (Model : in out Window_Model)
   is
      Old : constant Quick_Look_State := Model.Quick_Look;
   begin
      Touch_Header (Model);
      --  The zoom outlives the preview: a refresh of the listing closes
      --  and opens it again, and the window keeps the size it was given.
      Model.Quick_Look :=
        (Zoom       => Model.Quick_Look.Zoom,
         Full_Size  => Model.Quick_Look.Full_Size,
         Box_Width  => Model.Quick_Look.Box_Width,
         Box_Height => Model.Quick_Look.Box_Height,
         Search     => Model.Quick_Look.Search,
         others     => <>);
      --  In a preview's own window a refresh opens the same file again: its
      --  page at its own size and its text are not read again for that.
      if Model.Preview_Window and then Old.Open then
         Model.Quick_Look.Kept := File_Key (Old);
         Model.Quick_Look.Full := Old.Full;
         Model.Quick_Look.Full_Width := Old.Full_Width;
         Model.Quick_Look.Full_Height := Old.Full_Height;
         Model.Quick_Look.Source_Width := Old.Source_Width;
         Model.Quick_Look.Source_Height := Old.Source_Height;
         Model.Quick_Look.Full_Own := Old.Full_Own;
         Model.Quick_Look.Full_Page := Old.Full_Page;
         Model.Quick_Look.Full_Box_Width := Old.Full_Box_Width;
         Model.Quick_Look.Full_Box_Height := Old.Full_Box_Height;
         Model.Quick_Look.Scroll_X := Old.Scroll_X;
         Model.Quick_Look.Scroll_Y := Old.Scroll_Y;
         Model.Quick_Look.Text := Old.Text;
         Model.Quick_Look.Text_Done := Old.Text_Done;
         Model.Quick_Look.Page_Text := Old.Page_Text;
         Model.Quick_Look.Page_Text_Of := Old.Page_Text_Of;
         Model.Quick_Look.Selection := Old.Selection;
         Model.Quick_Look.Scroll := Old.Scroll;
      end if;
      --  The search is kept for the next file too, but its field is gone.
      if Model.Focus_Value = Files.UI_Types.Focus_Preview_Search then
         Model.Focus_Value := Files.UI_Types.Focus_None;
      end if;
   end Reset_Quick_Look;

   function Scroll_Step (Lines : Integer) return Natural is
   begin
      if Lines = Integer'First then
         return Natural'Last;
      elsif Lines < 0 then
         return Natural (-Lines);
      else
         return Natural (Lines);
      end if;
   end Scroll_Step;

   procedure Reset_Rename_State
     (Model : in out Window_Model) is
   begin
      Touch (Model);
      Touch_Listing (Model);
      Model.Rename.Active := False;
      Model.Rename.Fields.Clear;
      --  A rename that has ended has no field to type into.
      if Model.Focus_Value = Files.UI_Types.Focus_Rename_Input then
         Model.Focus_Value := Files.UI_Types.Focus_None;
      end if;
   end Reset_Rename_State;

   function Is_Temporary_Rename
     (Model : Window_Model)
      return Boolean is
   begin
      if not Model.Temporary.Active then
         return False;
      end if;

      for Field of Model.Rename.Fields loop
         if Field.Item_Index = Temporary_Item_Index then
            return True;
         end if;
      end loop;

      return False;
   end Is_Temporary_Rename;

   procedure Clear_Root_Selector_State
     (Model : in out Window_Model) is
   begin
      Touch_Header (Model);
      Model.Root_Selector := (others => <>);
   end Clear_Root_Selector_State;

   function Item_Visible_At
     (Model      : Window_Model;
      Item_Index : Positive)
      return Boolean is
   begin
      Ensure_Visible_Map (Model);
      return Item_Index <= Natural (Model.Item_Visible_Rows.Length)
        and then Model.Item_Visible_Rows (Item_Index) /= 0;
   end Item_Visible_At;

   function Temporary_Is_Visible (Model : Window_Model) return Boolean is
   begin
      return Model.Temporary.Active;
   end Temporary_Is_Visible;

   function Temporary_Item (Model : Window_Model) return Files.Items.Directory_Item is
     (Files.Item_Lists.Make_Item
        (Parent_Path => Current_Path (Model),
         Name        => To_String (Model.Temporary.Name),
         Kind        =>
           (if Model.Temporary.Is_Directory then Files.Types.Directory_Item else Files.Types.Regular_File_Item),
         Classes     => Model.Temporary.Classes));

   function Visible_To_Item_Index
     (Model         : Window_Model;
      Visible_Index : Positive)
      return Natural is
   begin
      Ensure_Visible_Map (Model);
      return (if Visible_Index <= Natural (Model.Visible_Items.Length)
              then Model.Visible_Items (Visible_Index) else 0);
   end Visible_To_Item_Index;

   function Selection_Index_Of_Visible
     (Model         : Window_Model;
      Visible_Index : Positive)
      return Natural
   is
      Item_Index : constant Natural := Visible_To_Item_Index (Model, Visible_Index);
   begin
      if Item_Index = 0
        and then Temporary_Is_Visible (Model)
        and then Visible_Index = Visible_Count (Model)
      then
         return Temporary_Item_Index;
      end if;
      return Item_Index;
   end Selection_Index_Of_Visible;

   --  Map an item-list index to its 1-based visible-row index, or zero when
   --  the item is hidden by the current filter.
   function Item_To_Visible_Index
     (Model      : Window_Model;
      Item_Index : Positive)
      return Natural is
   begin
      Ensure_Visible_Map (Model);
      return (if Item_Index <= Natural (Model.Item_Visible_Rows.Length)
              then Model.Item_Visible_Rows (Item_Index) else 0);
   end Item_To_Visible_Index;

   function Selection_Contains
     (Model      : Window_Model;
      Item_Index : Natural)
      return Boolean
   is
   begin
      for Selected of Model.Selected_Item_Indexes loop
         if Selected = Item_Index then
            return True;
         end if;
      end loop;

      return False;
   end Selection_Contains;

   function Is_Selected (Flags : Selection_Flags; Item_Index : Natural) return Boolean is
     (Flags.Flags /= null and then Item_Index in Flags.Flags'Range and then Flags.Flags (Item_Index));

   function Selected_Flags
     (Model : Window_Model)
      return Selection_Flags
   is
      Last : constant Natural := Natural (Model.Items.Length);
   begin
      return Result : Selection_Flags do
         Result.Flags := new Flag_Array (1 .. Last);
         Result.Flags.all := [others => False];
         for Selected of Model.Selected_Item_Indexes loop
            if Selected in 1 .. Last then
               Result.Flags (Selected) := True;
            end if;
         end loop;
      end return;
   end Selected_Flags;

   overriding procedure Finalize (Flags : in out Selection_Flags) is
      procedure Free is new Ada.Unchecked_Deallocation (Flag_Array, Flag_Array_Access);
   begin
      Free (Flags.Flags);
   end Finalize;

   procedure Add_Selected_Index
     (Model      : in out Window_Model;
      Item_Index : Natural)
   is
   begin
      Touch_Selection (Model);
      if Item_Index /= 0 and then not Selection_Contains (Model, Item_Index) then
         Model.Selected_Item_Indexes.Append (Item_Index);
      end if;
   end Add_Selected_Index;

   procedure Remove_Selected_Index
     (Model      : in out Window_Model;
      Item_Index : Natural)
   is
   begin
      Touch_Selection (Model);
      if not Model.Selected_Item_Indexes.Is_Empty then
         for Index in reverse Model.Selected_Item_Indexes.First_Index .. Model.Selected_Item_Indexes.Last_Index loop
            if Model.Selected_Item_Indexes.Element (Index) = Item_Index then
               Model.Selected_Item_Indexes.Delete (Index);
            end if;
         end loop;
      end if;
   end Remove_Selected_Index;

   --  The single primary selected item index, falling back to the first entry
   --  of the multi-selection, or zero when nothing is selected.
   function Effective_Selected_Item_Index (Model : Window_Model) return Natural is
   begin
      if Model.Selected_Item_Index /= 0 then
         return Model.Selected_Item_Index;
      elsif not Model.Selected_Item_Indexes.Is_Empty then
         return Model.Selected_Item_Indexes.Element (Model.Selected_Item_Indexes.First_Index);
      else
         return 0;
      end if;
   end Effective_Selected_Item_Index;

   procedure Reconcile_Rename_With_Selection (Model : in out Window_Model) is
   begin
      Touch_Selection (Model);
      if not Model.Rename.Active then
         return;
      end if;

      --  The temporary create item keeps its rename field until it is
      --  explicitly committed or cancelled, so leave it untouched here.
      if Model.Temporary.Active then
         return;
      end if;

      --  Drop the inline field for any item that is no longer selected. This
      --  keeps a synchronized multi-rename in step with the live selection.
      --  The selection as flags, read once: a scan of it per field made a
      --  click during rename-all of a large folder take most of a second.
      declare
         Selected : constant Selection_Flags := Selected_Flags (Model);
      begin
         for Index in reverse Model.Rename.Fields.First_Index .. Model.Rename.Fields.Last_Index loop
            declare
               Item : constant Natural := Model.Rename.Fields.Element (Index).Item_Index;
            begin
               if not Selected (Item) then
                  --  A row's rename field goes: the rows change.
                  Touch (Model);
                  Model.Rename.Fields.Delete (Index);
               end if;
            end;
         end loop;
      end;

      if Model.Rename.Fields.Is_Empty then
         Model.Rename.Active := False;
         if Model.Focus_Value = Files.UI_Types.Focus_Rename_Input then
            Model.Focus_Value := Files.UI_Types.Focus_None;
         end if;
      end if;
   end Reconcile_Rename_With_Selection;

   function Group_Band
     (Model : Window_Model;
      Item  : Files.Items.Directory_Item)
      return Positive
   is
      --  Only what the mode bands by is read: the path's label for a label
      --  grouping, the filetype for a type grouping. Each costs a copy of the
      --  text per item, on every check of a large folder's order.
      By_Label : constant Boolean := Model.Grouping.Mode = Files.Preference_Types.Group_By_Label;
   begin
      return Files.Grouping.Band_Of
        (Model.Grouping.Mode, Item.Kind,
         (if Model.Grouping.Mode = Files.Preference_Types.Group_By_Type then To_String (Item.Filetype) else ""),
         Item.Modified_Available, Item.Modified_Time, Item.Size_Available, Item.Size,
         (if By_Label
          then Files.Settings.Path_References.Label_Of (Model.Grouping.Index, To_String (Item.Full_Path))
          else Files.Preference_Types.No_Label),
         Model.Grouping.Day);
   end Group_Band;

   procedure Clear_Overlay_State_For_Edit
     (Model : in out Window_Model) is
   begin
      Touch (Model);
      Clear_Root_Selector_State (Model);
      Hide_Command_Palette (Model);
   end Clear_Overlay_State_For_Edit;

   procedure Claim_Overlay_Input
     (Model : in out Window_Model) is
   begin
      Model.Type_Ahead_Buffer_Value := Null_Unbounded_String;
   end Claim_Overlay_Input;

   procedure Hide_Command_Palette
     (Model : in out Window_Model) is
   begin
      Model.Command_Palette.Open := False;
      Model.Command_Palette.Mode := Palette_Commands;
      Model.Command_Palette.Open_With_Targets.Clear;
      Model.Command_Palette.Open_With_Applications.Clear;
      Model.Command_Palette.Protected_Archives.Clear;
      Model.Command_Palette.First_Password := Null_Unbounded_String;
      Model.Command_Palette.Differed := False;
      Model.Command_Palette.Addable_Archives.Clear;
      Model.Command_Palette.Entry_Name := Null_Unbounded_String;
      Model.Command_Palette.Archive.Clear;
      Model.Command_Palette.Left_Folder := Null_Unbounded_String;
      Model.Command_Palette.Right_Folder := Null_Unbounded_String;
      Model.Command_Palette.Is_Compared := False;
      Model.Command_Palette.Differences := (others => <>);
      Model.Command_Palette.Archive_Names.Clear;
      Model.Command_Palette.Names_Read := False;
      Model.Command_Palette.Names_Readable := False;
      Guikit.Command_Palette.Reset (Model.Command_Palette.View);
   end Hide_Command_Palette;

   procedure Close_Command_Palette
     (Model : in out Window_Model) is
   begin
      Touch_Header (Model);
      Hide_Command_Palette (Model);
      if Model.Focus_Value = Files.UI_Types.Focus_Command_Palette then
         --  What the palette was opened over keeps going: the settings pane
         --  or the regexp helper beneath it, or a rename (or a new item's name) in progress, gets
         --  the keyboard back, its caret where it was, instead of leaving the
         --  edit drawn but deaf while Enter opens the item.
         Model.Focus_Value :=
           (if Model.Settings_Pane_Open then Files.UI_Types.Focus_Settings_Input
            elsif Model.Regexp_Helper.Open then Files.UI_Types.Focus_Regexp_Helper
            elsif Model.Rename.Active then Files.UI_Types.Focus_Rename_Input
            else Files.UI_Types.Focus_None);
      end if;
   end Close_Command_Palette;

   procedure Close_Root_Selector
     (Model : in out Window_Model) is
   begin
      Touch_Header (Model);
      Clear_Root_Selector_State (Model);
   end Close_Root_Selector;

   procedure Close_Label_Picker
     (Model : in out Window_Model) is
   begin
      Touch_Header (Model);
      Model.Label_Picker := (others => <>);
   end Close_Label_Picker;

   procedure Close_Regexp_Helper
     (Model : in out Window_Model) is
   begin
      Touch_Header (Model);
      Model.Regexp_Helper := (others => <>);
      if Model.Focus_Value = Files.UI_Types.Focus_Regexp_Helper then
         --  Back to the preview's search field it was opened from.
         Model.Focus_Value :=
           (if Model.Preview_Window and then Model.Quick_Look.Open and then Model.Quick_Look.Search.Focused
            then Files.UI_Types.Focus_Preview_Search
            else Files.UI_Types.Focus_None);
      end if;
   end Close_Regexp_Helper;

   procedure Close_Print_Dialog
     (Model : in out Window_Model) is
   begin
      Touch_Header (Model);
      Model.Printing.Shown := (others => <>);
   end Close_Print_Dialog;

   procedure Close_Sort_Menu
     (Model : in out Window_Model) is
   begin
      Touch_Header (Model);
      Model.Sort_Menu := (others => <>);
   end Close_Sort_Menu;

   procedure Close_Search_Menu
     (Model : in out Window_Model) is
   begin
      Touch_Header (Model);
      Model.Search_Bar.Menu_Open := False;
   end Close_Search_Menu;

   procedure Close_Context_Menu
     (Model : in out Window_Model) is
   begin
      Touch_Header (Model);
      Model.Context_Menu := (others => <>);
   end Close_Context_Menu;

   procedure Close_Quick_Look
     (Model : in out Window_Model) is
   begin
      Model.Slideshow := False;
      Touch_Header (Model);
      Reset_Quick_Look (Model);
      Model.Printing.Shown := (others => <>);
   end Close_Quick_Look;

   procedure Close_Tree_Panel
     (Model : in out Window_Model) is
   begin
      Touch_Header (Model);
      Model.Tree_Panel.Open := False;
      Files.Folder_Tree.Show_Searches (Model.Tree_Panel.Tree, Shown => True);
      --  Closing the sidebar also abandons any in-flight destination picker so
      --  a later reopen starts clean. Whether the picker opened the sidebar is
      --  kept for End_Tree_Pick, which reads it after closing.
      Model.Tree_Pick := (Opened_Panel => Model.Tree_Pick.Opened_Panel, others => <>);
      Model.Tree_Panel.Scroll := 0;
      Model.Tree_Panel.Keyboard := False;
   end Close_Tree_Panel;

   procedure End_Tree_Pick
     (Model : in out Window_Model) is
   begin
      if Model.Tree_Pick.Opened_Panel then
         Close_Tree_Panel (Model);
      else
         Clear_Tree_Pick (Model);
      end if;
      Model.Tree_Pick.Opened_Panel := False;
   end End_Tree_Pick;

   procedure Close_Settings_Pane
     (Model : in out Window_Model) is
   begin
      if not Model.Settings_Pane_Open then
         return;
      end if;
      Touch_Header (Model);
      Model.Settings_Pane_Open := False;
      --  What was saved is weighed only while the pane is open; do not keep
      --  a copy of every label, favorite and recent item past it.
      Model.Settings_Saved_Value := (others => <>);
      if Model.Focus_Value = Files.UI_Types.Focus_Settings_Input then
         Model.Focus_Value := Files.UI_Types.Focus_None;
      end if;
   end Close_Settings_Pane;

   function Released_Process return Files.Jobs.Process.Session is
      Idle : Files.Jobs.Process.Session;
   begin
      return Idle;
   end Released_Process;

   --  An idle folder-size session, to release a held one by assignment
   --  (the transfer and process ones are Support's).
   function Released_Scan return Files.Folder_Size.Session is
      Idle : Files.Folder_Size.Session;
   begin
      return Idle;
   end Released_Scan;

   procedure Reset_Type_Ahead
     (Model : in out Window_Model) is
   begin
      Touch_Header (Model);
      Model.Type_Ahead_Buffer_Value := Null_Unbounded_String;
   end Reset_Type_Ahead;

   function Selected_Index
     (Model : Window_Model)
      return Natural is
   begin
      if Model.Selected_Item_Index = Temporary_Item_Index then
         if Temporary_Is_Visible (Model) then
            return Visible_Count (Model);
         end if;

         return 0;
      end if;

      if Model.Selected_Item_Index = 0 then
         return 0;
      end if;

      return Item_To_Visible_Index (Model, Positive (Model.Selected_Item_Index));
   end Selected_Index;

   function Selected_Count
     (Model : Window_Model)
      return Natural is
   begin
      if not Model.Selected_Item_Indexes.Is_Empty then
         return Natural (Model.Selected_Item_Indexes.Length);
      elsif Selected_Index (Model) /= 0 then
         return 1;
      else
         return 0;
      end if;
   end Selected_Count;

   function Selected_Item
     (Model : Window_Model)
      return Files.Items.Directory_Item
   is
      Item_Index : constant Natural := Effective_Selected_Item_Index (Model);
   begin
      if Selected_Count (Model) = 0 then
         return Files.Item_Lists.Make_Item ("", "", Files.Types.Unknown_Item);
      elsif Item_Index = Temporary_Item_Index then
         return Temporary_Item (Model);
      end if;

      return Model.Items.Element (Positive (Item_Index));
   end Selected_Item;

   procedure For_Each_Selected_Item
     (Model : Window_Model;
      Visit : not null access procedure (Item : Files.Items.Directory_Item);
      Limit : Natural := Natural'Last)
   is
      Visited : Natural := 0;
   begin
      if Selected_Count (Model) = 0 or else Model.Items.Is_Empty then
         return;
      end if;

      declare
         Selected : constant Selection_Flags := Selected_Flags (Model);
      begin
         for Index in Model.Items.First_Index .. Model.Items.Last_Index loop
            exit when Visited >= Limit;
            if Selected (Index) then
               Visit (Model.Items (Index));
               Visited := Visited + 1;
            end if;
         end loop;
      end;
   end For_Each_Selected_Item;

   function Selected_Items
     (Model : Window_Model;
      Limit : Natural := Natural'Last)
      return Files.Items.Item_Vectors.Vector
   is
      Result : Files.Items.Item_Vectors.Vector;

      procedure Add (Item : Files.Items.Directory_Item) is
      begin
         Result.Append (Item);
      end Add;
   begin
      For_Each_Selected_Item (Model, Add'Access, Limit);
      return Result;
   end Selected_Items;

   function Selected_Paths
     (Model : Window_Model)
      return Files.Types.String_Vectors.Vector
   is
      Paths : Files.Types.String_Vectors.Vector;

      procedure Note (Item : Files.Items.Directory_Item) is
      begin
         Paths.Append (Item.Full_Path);
      end Note;
   begin
      For_Each_Selected_Item (Model, Note'Access);
      return Paths;
   end Selected_Paths;

   function Outermost_Items (Model : Window_Model) return Files.Items.Item_Vectors.Vector is
      use type Files.Types.Item_Kind;
      Folders : Files.Types.String_Sets.Set;
      Result  : Files.Items.Item_Vectors.Vector;

      procedure Note_Folder (Item : Files.Items.Directory_Item) is
      begin
         if Item.Kind = Files.Types.Directory_Item then
            Folders.Include (To_String (Item.Full_Path));
         end if;
      end Note_Folder;

      --  Whether a folder on the way to Path is selected too. A backslash is
      --  part of a name in a path that starts with '/'.
      function Is_Inside (Path : String) return Boolean is
        (for some Index in Path'First + 1 .. Path'Last =>
           (Path (Index) = '/' or else (Path (Index) = '\' and then Path (Path'First) /= '/'))
           and then Folders.Contains (Path (Path'First .. Index - 1)));

      procedure Add (Item : Files.Items.Directory_Item) is
      begin
         if not Is_Inside (To_String (Item.Full_Path)) then
            Result.Append (Item);
         end if;
      end Add;
   begin
      For_Each_Selected_Item (Model, Note_Folder'Access);
      For_Each_Selected_Item (Model, Add'Access);
      return Result;
   end Outermost_Items;

   procedure Restore_Selection
     (Model        : in out Window_Model;
      Paths        : Files.Types.String_Vectors.Vector;
      Primary_Path : String)
   is
      --  Runs on every refresh, so a large Select All must stay linear:
      --  hash the previous paths once instead of rescanning them per item.
      package Path_Sets is new Ada.Containers.Hashed_Sets
        (Element_Type        => UString,
         Hash                => Ada.Strings.Unbounded.Hash,
         Equivalent_Elements => Ada.Strings.Unbounded."=");

      First_Selected   : Natural := 0;
      Primary_Selected : Natural := 0;
      Previous_Paths   : Path_Sets.Set;
   begin
      Touch_Selection (Model);
      Model.Selected_Item_Index := 0;
      Model.Selected_Item_Indexes.Clear;
      Reset_Quick_Look (Model);

      Previous_Paths.Reserve_Capacity (Paths.Length);
      for Previous of Paths loop
         Previous_Paths.Include (Previous);
      end loop;

      if not Model.Items.Is_Empty and then not Previous_Paths.Is_Empty then
         for Index in Model.Items.First_Index .. Model.Items.Last_Index loop
            declare
               --  Read in place: Element copied the whole item, three times.
               Item : Files.Items.Directory_Item renames Model.Items (Index);
            begin
               if Item_Visible_At (Model, Index)
                 and then Previous_Paths.Contains (Item.Full_Path)
               then
                  --  Indexes ascend and the list was cleared above, so each is
                  --  new; appending directly avoids a linear duplicate check.
                  Model.Selected_Item_Indexes.Append (Natural (Index));
                  if First_Selected = 0 then
                     First_Selected := Natural (Index);
                  end if;
                  if Item.Full_Path = Primary_Path then
                     Primary_Selected := Natural (Index);
                  end if;
                  --  The anchor is a selected item: its new index, found on
                  --  the way, so a shift-extend after the reload need not
                  --  search for it.
                  if Item.Full_Path = Model.Range_Anchor_Path then
                     Model.Range_Anchor_Item := Natural (Index);
                  end if;
               end if;
            end;
         end loop;
      end if;

      Model.Selected_Item_Index :=
        (if Primary_Selected /= 0 then Primary_Selected else First_Selected);
      Model.Info_Pane_Scroll := 0;
      Reconcile_Rename_With_Selection (Model);
   end Restore_Selection;

   function Selection_Includes_Temporary
     (Model : Window_Model)
      return Boolean is
   begin
      if not Temporary_Is_Visible (Model) then
         return False;
      elsif Model.Selected_Item_Index = Temporary_Item_Index then
         return True;
      end if;

      for Index of Model.Selected_Item_Indexes loop
         if Index = Temporary_Item_Index then
            return True;
         end if;
      end loop;

      return False;
   end Selection_Includes_Temporary;

   procedure Clear_Folder_Size
     (Model       : in out Window_Model;
      Listing_Too : Boolean := True) is
   begin
      --  Released, not driven: a measurement still running is stopped by its
      --  last handle going.
      Model.Folder_Scan := Released_Scan;
      if Model.Folder_Progress_Bytes /= 0 then
         Note_Folder_Sizes (Model);
         Model.Folder_Progress_Bytes := 0;
      end if;
      if not Model.Folder_Sizes.Is_Empty then
         Note_Folder_Sizes (Model);
         Model.Folder_Sizes.Clear;
      end if;
      if Listing_Too then
         Clear_Listing_Totals (Model);
      end if;
   end Clear_Folder_Size;

   procedure Note_Listing_Totals (Model : in out Window_Model) is
   begin
      Touch_Header (Model);
      Model.Listing_Totals_Revision := Bumped (Model.Listing_Totals_Revision);
   end Note_Listing_Totals;

   procedure Note_Media_Details (Model : in out Window_Model) is
   begin
      Touch_Header (Model);
      Model.Media_Details_Revision := Bumped (Model.Media_Details_Revision);
   end Note_Media_Details;

   procedure Clear_Listing_Totals (Model : in out Window_Model) is
   begin
      Model.Listing_Scan := Released_Scan;
      Model.Listing_Targeted := False;
      Model.Listing_Folders.Clear;
      if not Model.Listing_Totals.Is_Empty or else Model.Listing_Progress_Bytes /= 0 then
         Note_Listing_Totals (Model);
         Model.Listing_Totals.Clear;
         Model.Listing_Progress_Bytes := 0;
      end if;
   end Clear_Listing_Totals;

   procedure Note_Path_Move
     (Model : in out Window_Model;
      From  : String;
      To    : String) is
   begin
      if From /= "" and then To /= "" and then From /= To then
         Model.Path_Move_Queue.Append
           (Files.Types.Path_Move'
              (From => To_Unbounded_String (From), To => To_Unbounded_String (To), Kind => Files.Types.Moved));
      end if;
   end Note_Path_Move;

   procedure Set_Info_Pane_Scroll_Lines
     (Model : in out Window_Model;
      Lines : Natural) is
   begin
      if Model.Info_Pane_Scroll = Lines then
         return;
      end if;

      Model.Scroll_Revision_Value := Bumped (Model.Scroll_Revision_Value);
      Model.Info_Pane_Scroll := Lines;
   end Set_Info_Pane_Scroll_Lines;

   --  An idle transfer session, to release a held one by assignment: the
   --  model only holds the job handles; Files.Operations drives them.
   --
   --  @return A session holding no job.
   function Released_Transfer return Files.Jobs.Process.Session is
      Idle : Files.Jobs.Process.Session;
   begin
      return Idle;
   end Released_Transfer;

   procedure End_Foreground_Job (Model : in out Window_Model) is
   begin
      --  Released, not driven: a helper still running is stopped and reaped
      --  by its last handle going (Files.Jobs.Process).
      Model.Paste_Exec_Job := Released_Transfer;
      Model.Operation_Job := Released_Process;
      Model.Operation_Merge_Deferred := False;
      Model.Operation_Label_Key := Null_Unbounded_String;
      Model.Operation_Name := Null_Unbounded_String;
      Model.Paste_Exec := (others => <>);
      Model.Foreground_Kind := No_Foreground_Job;
      Model.Foreground_Paused := False;
      --  Only the progress dialog goes; the reload that follows a job moves
      --  the rows itself.
      Touch_Header (Model);
   end End_Foreground_Job;

end Files.Model.Support;
