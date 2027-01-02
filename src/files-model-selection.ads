with Ada.Containers.Vectors;

--  The selection over the visible rows: single, multi and range selection,
--  keyboard movement, type-ahead, and queries of what is selected.
package Files.Model.Selection is

   --  The fixed end a shift-extended selection grows from: the item last
   --  selected by a plain click, a Ctrl click or a cursor move
   --  (Select_Visible, Toggle_Visible_Selection), which a range
   --  (Select_Visible_Range) keeps. Successive shift-clicks or shift-arrows
   --  so grow the range from where it began, not from the moving cursor; a
   --  Ctrl click starts the next range at the item it clicked. When that item
   --  is no longer shown, the cursor itself.
   --
   --  @param Model Model to inspect.
   --  @return Anchor visible index, or zero when nothing is selected.
   function Range_Anchor
     (Model : Window_Model)
      return Natural;

   --  Whether Move in Direction would wrap past an edge of the
   --  listing (to the other end, or to the next column). Extending a range
   --  stops at the edge instead.
   --
   --  @param Model Model to inspect.
   --  @param Direction Arrow-key direction.
   --  @return True when the move would wrap.
   function Move_Would_Wrap
     (Model     : Window_Model;
      Direction : Guikit.Input.Navigation_Direction)
      return Boolean;

   --  Select a visible item by one-based visible index; it becomes the
   --  Range_Anchor a later shift-extended range grows from.
   --
   --  @param Model Model to update.
   --  @param Visible_Index One-based visible item index.
   procedure Select_Visible
     (Model         : in out Window_Model;
      Visible_Index : Positive);

   --  Visible indexes, in the order they are taken. On the heap: a marquee
   --  over a large folder names thousands, too many for a stack array.
   package Visible_Index_Lists is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Positive);

   subtype Visible_Index_List is Visible_Index_Lists.Vector;

   --  Select exactly Indexes (out of range ones are skipped, repeats count
   --  once), the last one primary: what Clear and a
   --  Toggle_Visible_Selection per index do, in one pass over the items
   --  rather than one per index (a marquee drag does this on every move).
   --
   --  @param Model Model to update.
   --  @param Indexes One-based visible indexes to select.
   procedure Select_Visible_Set
     (Model   : in out Window_Model;
      Indexes : Visible_Index_List);

   --  What the visible rows are now: it changes whenever the rows may have
   --  moved (a new listing, filter or search, the create row shown or
   --  removed), so rows worked out from the model can be kept while it holds.
   --
   --  @param Model Model to read.
   --  @return A key for the current visible rows.
   function Visible_Rows_Key
     (Model : Window_Model)
      return Natural;

   --  Toggle a visible item in the deterministic multi-selection set; it
   --  becomes the Range_Anchor, selected or not, as in other file managers.
   --
   --  @param Model Model to update.
   --  @param Visible_Index One-based visible item index.
   procedure Toggle_Visible_Selection
     (Model         : in out Window_Model;
      Visible_Index : Positive);

   --  Select a deterministic inclusive visible range. The range keeps its
   --  anchor: Range_Anchor stays at Anchor_Index (normally Range_Anchor
   --  already), however the cursor moved to Target_Index.
   --
   --  @param Model Model to update.
   --  @param Anchor_Index One-based range anchor in the visible projection.
   --  @param Target_Index One-based range target in the visible projection.
   procedure Select_Visible_Range
     (Model        : in out Window_Model;
      Anchor_Index : Positive;
      Target_Index : Positive);

   --  Select all currently visible loaded directory items.
   --
   --  Temporary create-file items are excluded because they do not exist on
   --  disk until committed.
   --
   --  @param Model Model to update.
   procedure Select_All_Visible
     (Model : in out Window_Model);

   --  Clear the deterministic multi-selection set and primary selection.
   --
   --  @param Model Model to update.
   procedure Clear
     (Model : in out Window_Model);

   --  @param Model Model to inspect.
   --  @return True when the selection is one regular file.
   function One_File_Selected (Model : Window_Model) return Boolean;

   --  Whether a selected item is a picture that can be turned without losing
   --  anything (Files.File_Types.Is_Turnable_Picture).
   --
   --  @param Model Model to inspect.
   --  @return True when the selection holds one.
   function Includes_Turnable_Picture (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @return Whether a picture of any format is selected.
   function Includes_Picture (Model : Window_Model) return Boolean;

   --  The picture a slideshow shows next: the first after the selected item
   --  in the order shown, and after the last the first again.
   --
   --  @param Model Model to inspect.
   --  @param From_Selected The selected item itself when it is a picture.
   --  @return Its visible index; 0 when the view shows no picture.
   function Next_Picture (Model : Window_Model; From_Selected : Boolean := False) return Natural;

   --  The song played after the selected one: the next in the order shown,
   --  none after the last.
   --
   --  @param Model Model to inspect.
   --  @param Around After the last comes the first, and the only one itself.
   --  @return Its visible index; 0 when none follows.
   function Next_Sound (Model : Window_Model; Around : Boolean := False) return Natural;

   --  One of the songs shown that Heard has not.
   --
   --  @param Model Model to inspect.
   --  @param Heard The full paths of those to leave out.
   --  @param Pick Which of the others: any number, as chance has it.
   --  @return Its visible index; 0 when Heard has them all.
   function Shuffled_Sound
     (Model : Window_Model; Heard : Files.Types.String_Sets.Set; Pick : Natural) return Natural;

   --  Select the visible items whose names match Pattern
   --  (Files.Prompts.Matches), in place of the selection.
   --
   --  @param Model Model to update.
   --  @param Pattern What was typed.
   procedure Select_Matching (Model : in out Window_Model; Pattern : String);

   --  @param Model Model to inspect.
   --  @param Pattern What was typed.
   --  @return How many visible items Select_Matching would select.
   function Matching_Count (Model : Window_Model; Pattern : String) return Natural;

   --  Invert the selection across the currently visible loaded items.
   --
   --  Every visible directory item that is currently selected becomes
   --  unselected and every visible unselected item becomes selected. The
   --  current directory and view stay intact. Temporary create-file items are
   --  excluded because they do not exist on disk until committed.
   --
   --  @param Model Model to update.
   procedure Invert
     (Model : in out Window_Model);

   --  Clear the entire selection (deselect all visible items).
   --
   --  @param Model Model to update.
   procedure Deselect_All
     (Model : in out Window_Model);

   --  Where the keyboard is in the list: the primary selection, or -- after
   --  a Move_Cursor -- an item apart from it, selected or not. Arrows move
   --  from here, and it is what a reveal brings into view.
   --
   --  @param Model Model to inspect.
   --  @return The cursor's visible index, or zero with nothing selected and
   --    no cursor moved.
   function Keyboard_Cursor (Model : Window_Model) return Natural;

   --  @param Model Model to inspect.
   --  @return Whether the cursor stands apart from the selection (it was
   --    moved by Move_Cursor and nothing has changed the selection since).
   function Cursor_Is_Detached (Model : Window_Model) return Boolean;

   --  How Move_Cursor moves.
   type Cursor_Move is (Cursor_Step, Cursor_First, Cursor_Last, Cursor_Page_Up, Cursor_Page_Down);

   --  Move the keyboard cursor without changing the selection (Ctrl with an
   --  arrow, Home, End or a page key, as in other file managers). A step
   --  stops at an edge of the listing where a selecting one would wrap.
   --
   --  @param Model Model to update.
   --  @param Move The kind of move.
   --  @param Direction The direction of a Cursor_Step.
   --  @param Page_Rows The grid rows a page move spans.
   procedure Move_Cursor
     (Model     : in out Window_Model;
      Move      : Cursor_Move;
      Direction : Guikit.Input.Navigation_Direction := Guikit.Input.Move_Right;
      Page_Rows : Positive := 1);

   --  Select the item at the keyboard cursor, or take it out of the
   --  selection (Ctrl+Space); the cursor stays on it.
   --
   --  @param Model Model to update.
   procedure Toggle_At_Cursor (Model : in out Window_Model);

   --  Move selection in the visible projection with wraparound.
   --
   --  @param Model Model to update.
   --  @param Direction Direction requested by user input.
   procedure Move
     (Model     : in out Window_Model;
      Direction : Guikit.Input.Navigation_Direction);

   --  Select the first visible item (visible index one).
   --
   --  Clears the selection when nothing is visible. Intended for the keyboard
   --  Home shortcut while the file grid is focused.
   --
   --  @param Model Model to update.
   procedure Select_First_Visible
     (Model : in out Window_Model);

   --  Select the last visible item (the highest visible index).
   --
   --  Clears the selection when nothing is visible. Intended for the keyboard
   --  End shortcut while the file grid is focused.
   --
   --  @param Model Model to update.
   procedure Select_Last_Visible
     (Model : in out Window_Model);

   --  Move the single selection by whole pages within the visible projection.
   --
   --  A page spans Page_Rows grid rows, i.e. Page_Rows times the selection grid
   --  column stride items. Movement clamps at the first and last visible item
   --  (no wraparound). With nothing selected the first visible item is chosen.
   --  Intended for the keyboard Page Up / Page Down shortcuts while the file
   --  grid is focused.
   --
   --  @param Model Model to update.
   --  @param Page_Rows Number of grid rows spanned by one page.
   --  @param Down Move toward the last item when True, toward the first when False.
   procedure Move_By_Page
     (Model     : in out Window_Model;
      Page_Rows : Positive;
      Down      : Boolean);

   --  Feed a typed printable character run to the grid type-ahead buffer.
   --
   --  Appends Text to the pending type-ahead prefix and jumps the single
   --  selection to the first visible item whose name starts with the prefix,
   --  scanning from the current selection and wrapping around. Repeatedly
   --  typing the same single letter cycles through the items beginning with it.
   --  A run that matches nothing leaves the current selection untouched. Intended
   --  for use only when the file grid is focused (no text field active).
   --
   --  @param Model Model to update.
   --  @param Text Printable UTF-8 character run typed by the user.
   --  @param Matched Set True when a matching item was selected.
   procedure Type_Ahead_Input
     (Model   : in out Window_Model;
      Text    : String;
      Matched : out Boolean);

   --  Clear the pending grid type-ahead prefix.
   --
   --  @param Model Model to update.
   procedure Reset_Type_Ahead
     (Model : in out Window_Model);

   --  Return the pending grid type-ahead prefix.
   --
   --  @param Model Model to inspect.
   --  @return Current type-ahead prefix, or an empty string when idle.
   function Type_Ahead_Buffer
     (Model : Window_Model)
      return String;

   --  Set the visible grid column count used by vertical selection movement.
   --
   --  @param Model Model to update.
   --  @param Columns Number of visible item columns; values below one are ignored.
   procedure Set_Grid_Columns
     (Model   : in out Window_Model;
      Columns : Positive);

   --  Record how many item rows the main view shows, for Page Up and Page
   --  Down. The shell measures it from the rendered layout before each key.
   --
   --  @param Model Model to update.
   --  @param Rows Whole item rows in view.
   procedure Set_Page_Rows
     (Model : in out Window_Model;
      Rows  : Positive);

   --  Return the rows Page Up and Page Down move by (ten until measured).
   --
   --  @param Model Model to inspect.
   --  @return Rows per page.
   function Page_Rows
     (Model : Window_Model)
      return Positive;

   --  Return whether a visible item is selected.
   --
   --  @param Model Model to inspect.
   --  @param Visible_Index One-based visible item index.
   --  @return True when the visible item is selected.
   function Is_Selected
     (Model         : Window_Model;
      Visible_Index : Positive)
      return Boolean;

   --  Return the selected visible index.
   --
   --  @param Model Model to inspect.
   --  @return One-based visible selected index, or zero when nothing is selected.
   function Selected_Index
     (Model : Window_Model)
      return Natural;

   --  Return the number of selected items.
   --
   --  @param Model Model to inspect.
   --  @return Selected item count.
   function Selected_Count
     (Model : Window_Model)
      return Natural;

   --  Return the selected item name.
   --
   --  @param Model Model to inspect.
   --  @return Selected item name or an empty string.
   function Selected_Name
     (Model : Window_Model)
      return String;

   --  Return the selected item.
   --
   --  @param Model Model to inspect.
   --  @return Selected item, or a default empty item when no selection exists.
   function Selected_Item
     (Model : Window_Model)
      return Files.Items.Directory_Item;

   --  Return the selected items in deterministic loaded-item order.
   --
   --  @param Model Model to inspect.
   --  @param Limit At most this many, the first in that order.
   --  @return Selected directory items, excluding transient create-file items.
   function Selected_Items
     (Model : Window_Model;
      Limit : Natural := Natural'Last)
      return Files.Items.Item_Vectors.Vector;

   --  Visit the selected items in the order Selected_Items lists them,
   --  without copying them: Item is the model's own, for the duration of the
   --  call. For a caller that reads each once (a total, a test for any
   --  archive), where copying a large selection cost more than the work.
   --
   --  @param Model Model to inspect.
   --  @param Visit Called once per selected loaded item.
   procedure For_Each_Selected_Item
     (Model : Window_Model;
      Visit : not null access procedure (Item : Files.Items.Directory_Item));

   --  Whether a selected loaded item is an archive Extract can open (by its
   --  name, Files.File_Types.Is_Extractable_Archive). Every snapshot asks
   --  (the Extract command's status), so the answer is kept with the
   --  selection and rows revisions it was worked out at, and the selection is
   --  walked again only after either moved: after a Select All of a large
   --  folder each build walked it whole.
   --
   --  @param Model Model to inspect.
   --  @return True when a selected item is an archive.
   function Has_Archive (Model : Window_Model) return Boolean;

   --  The selected items that lie in no other selected folder, in the order
   --  Selected_Items lists them: what a delete, a copy, a move, a compress
   --  and a drag act on. A folder open in place, and search results, list a
   --  folder beside what is in it, and the folder takes all of that along.
   --
   --  @param Model Model to inspect.
   --  @return The outermost selected items, no transient create-file item.
   function Outermost_Items (Model : Window_Model) return Files.Items.Item_Vectors.Vector;

   --  @param Model Model to inspect.
   --  @return The full paths of Outermost_Items.
   function Outermost_Paths (Model : Window_Model) return Files.Types.String_Vectors.Vector;

   --  The full paths of the selected items, in the order Selected_Items
   --  lists them: what Open With and a label act on.
   --
   --  @param Model Model to inspect.
   --  @return The selected loaded items' full paths.
   function Selected_Paths
     (Model : Window_Model)
      return Files.Types.String_Vectors.Vector;

   --  Restore the loaded, visible items present in a previous selection. Item
   --  paths provide identity across sorting and reloads; Primary_Path restores
   --  the keyboard anchor when that item still exists.
   --
   --  @param Model Model whose selection is replaced.
   --  @param Paths Full paths of the previously selected items
   --    (Selected_Paths).
   --  @param Primary_Path Full path of the previous primary item, or empty.
   procedure Restore
     (Model        : in out Window_Model;
      Paths        : Files.Types.String_Vectors.Vector;
      Primary_Path : String);

   --  Whether the selection is two files and nothing else: what Compare
   --  takes.
   --
   --  @param Model Model to inspect.
   --  @return True when exactly two items are selected and both are files.
   function Two_Files_Selected (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @return Whether exactly two folders are selected, neither in the other.
   function Two_Folders_Selected (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @return Whether one PDF is selected and nothing else.
   function One_PDF_Selected (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @return Whether two items or more are selected and all of them are PDFs.
   function Several_PDFs_Selected (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @return Whether a selected file or folder has permissions that can be
   --    changed here.
   function Permissions_Can_Change (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @return Whether exactly one file is selected and it is a music file.
   function One_Sound_Selected (Model : Window_Model) return Boolean;

   --  Whether any selected item is a file, or a link, which may lead to one:
   --  what Extract Text takes.
   --
   --  @param Model Model to inspect.
   --  @return True when one is.
   function Includes_File (Model : Window_Model) return Boolean;

   --  Whether the selection is one folder and nothing else: what a new tab
   --  or window opens.
   --
   --  @param Model Model to inspect.
   --  @return True when exactly one item is selected and it is a folder.
   function One_Folder_Selected (Model : Window_Model) return Boolean;

   --  Return whether any selected item is the temporary create-file item.
   --
   --  @param Model Model to inspect.
   --  @return True when the selection includes the pending create-file item.
   function Includes_Temporary
     (Model : Window_Model)
      return Boolean;

   --  Which file metadata an editability check is about.
   type Editable_Metadata is (Ownership_Metadata, Permissions_Metadata);

   --  Whether the selection's What can be edited: exactly one real (not the
   --  temporary create row) item is selected outside a trash's files
   --  directory, the host can change What, and the item's What was read.
   --  The one rule behind the info pane's editors and the operations they
   --  run, so the pane never offers an edit the operation refuses.
   --
   --  @param Model Model to inspect.
   --  @param What The metadata asked about.
   --  @param Host_Supports Whether the host can change What: the window's
   --    sample for the pane, the host's own answer for the operation.
   --  @return True when What of the selected item can be edited.
   function Metadata_Editable
     (Model         : Window_Model;
      What          : Editable_Metadata;
      Host_Supports : Boolean)
      return Boolean;

   --  Why the selection's What cannot be edited, by Metadata_Editable's
   --  rule, the first reason that applies in this order: nothing selected,
   --  more than one item, the pending create row, the trash's files
   --  directory, a host that cannot change What, an item whose What was not
   --  read; or Metadata_Not_Refused when it can be.
   type Metadata_Refusal is
     (Metadata_Not_Refused,
      Metadata_None_Selected,
      Metadata_Several_Selected,
      Metadata_Create_Pending,
      Metadata_In_Trash,
      Metadata_Host_Unsupported,
      Metadata_Unread);

   --  @param Model Model to inspect.
   --  @param What The metadata asked about.
   --  @param Host_Supports Whether the host can change What.
   --  @return Why What of the selection cannot be edited, or
   --    Metadata_Not_Refused.
   function Metadata_Refusal_Of
     (Model         : Window_Model;
      What          : Editable_Metadata;
      Host_Supports : Boolean)
      return Metadata_Refusal;

   --  Select an item by name in the full loaded model. A selection made so
   --  (after a reload that names its item, Open Containing Folder, a new or
   --  renamed item) asks the window to scroll it into view: see
   --  Reveal_Is_Pending.
   --
   --  @param Model Model to update.
   --  @param Name Loaded item name to select.
   --  @return True when a matching visible item was selected.
   function Select_By_Name
     (Model : in out Window_Model;
      Name  : String)
      return Boolean;

   --  Select the visible item with this full path, as Select_By_Name does by
   --  name: it becomes the range anchor and the window scrolls it into view.
   --  A path is exact where a name is not (search results may list two items
   --  of one name).
   --
   --  @param Model Model to update.
   --  @param Path Full path of the item to select.
   --  @return True when a matching visible item was selected.
   function Select_By_Path
     (Model : in out Window_Model;
      Path  : String)
      return Boolean;

end Files.Model.Selection;
