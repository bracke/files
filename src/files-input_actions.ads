with Ada.Strings.Unbounded;
with Files.Preference_Types;
with Files.Print_Types;
with Files.Commands;
with Files.Quick_Look;
with Files.Sound_Types;
with Guikit.Input;
with Files.Search_Bar;
with Files.UI_Types;

--  The input actions Files.Events translates input into and Files.Controller
--  and Files.Interaction apply: plain values, in a unit of their own so the
--  controller need not depend on event translation, nor through it on the
--  rendering snapshot.
package Files.Input_Actions is

   --  What a right click landed on, from the top of what is drawn down:
   --  the open context menu, the details view's column header, the main
   --  view (an item, or the space between), a preview's text, a saved search
   --  in the folder tree, or anything else.
   type Right_Click_Target is
     (On_Context_Menu, On_Details_Header, On_Main_View, On_Preview_Text, On_Saved_Search, Elsewhere);

   type Input_Action_Kind is
     (No_Input_Action,
      Command_Input_Action,
      Selection_Input_Action,
      Scroll_Input_Action,
      Scrollbar_Drag_Begin_Input_Action,
      Column_Resize_Begin_Input_Action,
      Column_Reorder_Begin_Input_Action,
      Marquee_Begin_Input_Action,
      Zoom_Slider_Begin_Input_Action,
      Sound_Slider_Begin_Input_Action,
      Text_Click_Input_Action,
      Preview_Text_Input_Action,
      Settings_Click_Input_Action,
      Regexp_Click_Input_Action,
      Item_Click_Input_Action,
      Item_Drop_Input_Action,
      Root_Click_Input_Action,
      Breadcrumb_Click_Input_Action,
      Path_Favorite_Toggle_Input_Action,
      Tree_Click_Input_Action,
      Tree_Pick_Confirm_Input_Action,
      Command_Result_Click_Input_Action,
      Permission_Toggle_Input_Action,
      Ownership_Edit_Input_Action,
      Conflict_Click_Input_Action,
      Foreground_Job_Cancel_Input_Action,
      Foreground_Job_Pause_Input_Action,
      Search_Control_Input_Action,
      Search_Option_Input_Action,
      Label_Picker_Choice_Input_Action,
      Print_Dialog_Click_Input_Action,
      Context_Menu_Command_Input_Action,
      Right_Click_Input_Action);

   --  The navigation keys' moves, one mapping with every guikit application
   --  (Guikit.Input): the file grid, Quick Look's selection underneath, the
   --  root selector and the overlays' lists move by it.
   subtype Grid_Move is Guikit.Input.Grid_Move;

   --  @return The move for no navigation key.
   function No_Grid_Move return Grid_Move renames Guikit.Input.No_Grid_Move;

   --  @return The move for an arrow's step.
   function Grid_Step return Grid_Move renames Guikit.Input.Grid_Step;

   --  @return The move for Home: the first row.
   function Grid_First return Grid_Move renames Guikit.Input.Grid_First;

   --  @return The move for End: the last row.
   function Grid_Last return Grid_Move renames Guikit.Input.Grid_Last;

   --  @return The move for Page Up.
   function Grid_Page_Up return Grid_Move renames Guikit.Input.Grid_Page_Up;

   --  @return The move for Page Down.
   function Grid_Page_Down return Grid_Move renames Guikit.Input.Grid_Page_Down;

   --  Compared here as it was when the type was this package's own, so a
   --  `use Files.Input_Actions` still reaches it.
   --
   --  @param Left A move.
   --  @param Right Another move.
   --  @return True when they are the same move.
   function "=" (Left, Right : Grid_Move) return Boolean renames Guikit.Input."=";

   subtype Grid_Navigation is Guikit.Input.Grid_Navigation;

   --  The grid move Key names, ignoring modifiers (Guikit.Input).
   --
   --  @param Key Key pressed.
   --  @return Its move, or No_Grid_Move for a key that is no navigation key.
   function Grid_Navigation_Of (Key : Guikit.Input.Key_Code) return Grid_Navigation
     renames Guikit.Input.Grid_Navigation_Of;

   --  How far a list's highlight moves for a navigation key, in rows
   --  (Guikit.Input). The overlays' lists (the context and sort menus, the
   --  label picker) move by it.
   --
   --  @param Navigation The key's move (Grid_Navigation_Of).
   --  @param Rows How many rows the list has.
   --  @param Across Whether Left and Right step too.
   --  @return The signed step, 0 for none.
   function List_Step
     (Navigation : Grid_Navigation;
      Rows       : Natural;
      Across     : Boolean := False)
      return Integer
     renames Guikit.Input.List_Step;

   --  Which paste-conflict-dialog control a Conflict_Click_Input_Action hit.
   type Conflict_Button_Kind is
     (No_Conflict_Button,
      Conflict_Button_Replace,
      Conflict_Button_Skip,
      Conflict_Button_Rename,
      Conflict_Button_Cancel,
      Conflict_Button_Apply_All);

   --  A permission bit as the info pane's grid numbers them: 0 is others'
   --  execute, 8 the owner's read.
   subtype Permission_Bit is Natural range 0 .. 8;

   --  The region a wheel step or a scrollbar drag moves. No_Scroll_Target is
   --  over no scrollable region, and for the window's drag state, no drag.
   type Scroll_Target is
     (No_Scroll_Target,
      Scroll_Main_View,
      Scroll_Info_Pane,
      Scroll_Tree_Panel,
      Scroll_Settings_Pane,
      Scroll_Regexp_Helper,
      Scroll_Command_Palette,
      Scroll_Root_Selector,
      Scroll_Quick_Look,
      --  A full-size image preview's scroll bars: down its right edge, and
      --  across its bottom. Only their thumbs are dragged (no wheel).
      Scroll_Preview_Down,
      Scroll_Preview_Across,
      --  The image itself, larger than its box: dragged about in it.
      Scroll_Preview_Image);

   --  The scrollable region an overlay on top owns, if any: the wheel moves
   --  only that while the overlay is on top (Files.Events routes a wheel
   --  step to it, Files.Controller contains any other target). The
   --  folder-pick's own region is the tree.
   --
   --  @param Overlay The overlay on top.
   --  @return Its region, or No_Scroll_Target when it has none.
   function Overlay_Scroll_Target (Overlay : Files.UI_Types.Input_Overlay) return Scroll_Target is
     (case Overlay is
         when Files.UI_Types.Command_Palette_Overlay => Scroll_Command_Palette,
         when Files.UI_Types.Settings_Pane_Overlay   => Scroll_Settings_Pane,
         when Files.UI_Types.Regexp_Helper_Overlay   => Scroll_Regexp_Helper,
         when Files.UI_Types.Tree_Pick_Overlay       => Scroll_Tree_Panel,
         when Files.UI_Types.Root_Selector_Overlay   => Scroll_Root_Selector,
         when Files.UI_Types.Foreground_Job_Overlay
            | Files.UI_Types.Paste_Conflict_Overlay
            | Files.UI_Types.Sort_Menu_Overlay
            | Files.UI_Types.Search_Menu_Overlay
            | Files.UI_Types.Context_Menu_Overlay
            | Files.UI_Types.Print_Dialog_Overlay
            | Files.UI_Types.Label_Picker_Overlay      => No_Scroll_Target,
         when Files.UI_Types.Quick_Look_Overlay      => Scroll_Quick_Look);

   --  Translated input action: a kind, and only the fields that kind carries.
   type Input_Action (Kind : Input_Action_Kind := No_Input_Action) is record
      case Kind is
         when Command_Input_Action =>
            Command : Files.Commands.Command_Id := Files.Commands.No_Command;
         when Selection_Input_Action =>
            Direction : Guikit.Input.Navigation_Direction := Guikit.Input.Move_Right;
            --  Shift held: the selection extends from its anchor.
            Extend    : Boolean := False;
         when Scroll_Input_Action | Scrollbar_Drag_Begin_Input_Action =>
            Scroll_Lines       : Integer := 0;
            Scroll_Area        : Scroll_Target := No_Scroll_Target;
            --  Where on the thumb a scrollbar drag took hold.
            Scroll_Drag_Anchor : Integer := 0;
         when Column_Resize_Begin_Input_Action
            | Column_Reorder_Begin_Input_Action
            | Marquee_Begin_Input_Action
            | Zoom_Slider_Begin_Input_Action
         =>
            --  Where the drag began (framebuffer pixels); for a column drag
            --  the column, and for a resize its width when it began; for a
            --  marquee, whether it adds to the selection (Ctrl or Shift).
            Origin_X     : Natural := 0;
            Origin_Y     : Natural := 0;
            Column       : Files.Preference_Types.Optional_Detail_Column :=
              Files.Preference_Types.Optional_Detail_Column'First;
            Column_Width : Natural := 0;
            Additive     : Boolean := False;
            --  A reorder press that ends without crossing the drag threshold
            --  is a click on the column: this sort.
            Sort_Command : Files.Commands.Command_Id := Files.Commands.No_Command;
         when Sound_Slider_Begin_Input_Action =>
            --  A press on a slider of a preview's sound bar: which, and where
            --  along the window (framebuffer pixels).
            Slider   : Files.Sound_Types.Sound_Slider := Files.Sound_Types.No_Slider;
            Slider_X : Natural := 0;
         when Text_Click_Input_Action =>
            Focus_Target    : Files.UI_Types.Focus_Target := Files.UI_Types.Focus_None;
            Cursor_Position : Natural := 0;
            --  The item whose rename field was clicked (0 for another field).
            Field_Item      : Natural := 0;
            --  The pointer is dragged over the field: the text from
            --  where the press put the caret to Cursor_Position is selected.
            Extend_Selection : Boolean := False;
            --  A double click in the field: the word under it is selected.
            Select_Word      : Boolean := False;
         when Preview_Text_Input_Action =>
            --  A press on a preview's text, or the pointer dragged from it:
            --  where, and what the press selects by (a line's number: the
            --  line). Extend_To_Spot: what is selected goes on to there
            --  (Shift, or the drag).
            Spot           : Files.Quick_Look.Text_Spot;
            Unit           : Files.Quick_Look.Selection_Unit := Files.Quick_Look.By_Character;
            Extend_To_Spot : Boolean := False;
         when Settings_Click_Input_Action | Regexp_Click_Input_Action | Command_Result_Click_Input_Action =>
            --  Where the click landed, for the component's own hit test.
            Click_X : Integer := 0;
            Click_Y : Integer := 0;
         when Item_Click_Input_Action =>
            --  Which modifiers toggle or extend the selection is the
            --  controller's (Handle_Item_Click), read from the click's own.
            Item_Index      : Natural := 0;
            Activate        : Boolean := False;
            --  The click hit a folder's arrow in the Details list: the
            --  folder opens or closes in place, and nothing is selected.
            Folder_Arrow    : Boolean := False;
         when Item_Drop_Input_Action =>
            --  The item a drag of the selection was released on; the
            --  release's Ctrl copies, otherwise the selection moves.
            Drop_Target : Natural := 0;
            --  With no item: the folder it goes into (another tab's).
            Drop_Path   : Ada.Strings.Unbounded.Unbounded_String;
         when Root_Click_Input_Action =>
            Root_Index : Natural := 0;
         when Breadcrumb_Click_Input_Action =>
            Segment_Index : Natural := 0;
         when Tree_Click_Input_Action =>
            Tree_Node : Natural := 0;
            --  The click hit the node's expander, not its name.
            Expander  : Boolean := False;
         when Permission_Toggle_Input_Action =>
            Bit : Permission_Bit := 0;
         when Ownership_Edit_Input_Action =>
            --  The group is edited, else the owner.
            Edit_Group : Boolean := False;
         when Conflict_Click_Input_Action =>
            Conflict_Button : Conflict_Button_Kind := No_Conflict_Button;
         when Print_Dialog_Click_Input_Action =>
            Print_Button : Files.Print_Types.Print_Button_Kind := Files.Print_Types.No_Print_Button;
         when Search_Control_Input_Action =>
            --  The search bar's control pressed.
            Search_Control : Files.Search_Bar.Control := Files.Search_Bar.Control'First;
         when Search_Option_Input_Action =>
            --  The option chosen in the bar's open menu.
            Search_Option : Positive := 1;
         when Label_Picker_Choice_Input_Action =>
            --  The chosen swatch (No_Label clears).
            Label : Files.Preference_Types.Color_Label := Files.Preference_Types.No_Label;
         when Context_Menu_Command_Input_Action =>
            --  The command of the context-menu row clicked.
            Menu_Command : Files.Commands.Command_Id := Files.Commands.No_Command;
         when Right_Click_Input_Action =>
            --  Where the context menu opens, what lies there, and the item
            --  drawn there in the snapshot (0 for none).
            Menu_X      : Natural := 0;
            Menu_Y      : Natural := 0;
            Clicked_On  : Right_Click_Target := Elsewhere;
            Target_Item : Natural := 0;
         when No_Input_Action
            | Path_Favorite_Toggle_Input_Action
            | Tree_Pick_Confirm_Input_Action
            | Foreground_Job_Cancel_Input_Action
            | Foreground_Job_Pause_Input_Action =>
            null;
      end case;
   end record;

end Files.Input_Actions;
