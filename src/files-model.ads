with Guikit.Shared_Bytes;
with Files.Filter_Terms;
with Files.Text_Case;
with Files.Media_Facts;
with Files.Preference_Types;
with Files.Items;
with Ada.Calendar;
private with Ada.Real_Time;
private with Files.Desktop_Application_Types;
private with Files.Jobs.Process;
private with Files.Paste_States;
private with Files.Print_Types;
private with Guikit.Regexp_Builder;
private with Files.Search_Bar;
with Ada.Containers.Hashed_Maps;
with Ada.Containers.Ordered_Maps;
with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;
with Ada.Strings.Unbounded.Hash;

with Files.Folder_Differences;
with Files.File_System_Types;
with Files.File_Types;
private with Files.Folder_Tree;
private with Files.Settings.Path_References;
private with Files.Folder_Size;
private with Files.Document_Text;
with Files.Quick_Look;
with Files.Sound_Types;
with Files.Settings;
private with Guikit.Command_Palette;
with Guikit.Input;
with Guikit.Text_Preview;
private with Guikit.Row_Form;
private with Guikit.Settings_Panel;
private with Guikit.Text_Fields;
with Files.Types;
with Files.UI_Types;
private with Files.Undo.History;

--  Directory state, selection, filtering, history, input state, and pane state.
package Files.Model is
   subtype UString is Files.Types.UString;

   type Window_Model is private;

   --  Initialize a window model for a loaded directory.
   --
   --  @param Model Model to initialize.
   --  @param Directory_Path Current directory path.
   --  @param Items Loaded directory items.
   --  @param Home_Path Current user's home directory path.
   --  @param Default_View_Mode Initial view mode.
   procedure Initialize
     (Model             : out Window_Model;
      Directory_Path    : String;
      Items             : Files.Items.Item_Vectors.Vector;
      Home_Path         : String;
      Default_View_Mode : Files.Preference_Types.View_Mode := Files.Preference_Types.Small_Icons);

   --  The revision counters. A view keeps what it built and asks these
   --  which parts are stale; every counter wraps at Natural'Last and is only
   --  ever compared for equality. Mutators move them through one helper
   --  each in Files.Model.Support, never by hand:
   --
   --    Helper (Support)   Moves                         Read by
   --    Touch              Revision, Rows_Revision       snapshot: full rebuild
   --    Touch_Rename       Revision, Rename_Revision     snapshot: patch rename rows
   --    Touch_Selection    Revision, Selection_Revision  snapshot: patch selected flags
   --    Touch_Header       Revision                      snapshot: header-only build
   --    Touch_Info         Revision, Info_Revision       snapshot: info-pane rows
   --    Note_Folder_Sizes  Revision, Folder_Sizes.Revision  selection total, info pane
   --    Note_Listing_Totals  Revision, Listing_Totals.Revision  snapshot: patch folder rows' sizes
   --    Note_Media_Details  Revision, Media_Details.Revision  snapshot: patch the rows' media columns
   --    Touch_Overlay      Overlay_Revision              window: model-drawn overlays
   --    Touch_Scroll       Scroll_Revision               snapshot: scroll patch
   --    Touch_Listing      Listing_Revision              Refresh: stale background reads
   --    (navigation)       View_Incarnation              Refresh: view still on screen
   --    Note_Settings_Changed  Settings_Revision         window: settings sharing
   --
   --  A mutator calls the narrowest helper that covers what it changed;
   --  a change no narrower helper covers calls Touch.

   --  Return the model's change revision -- a counter bumped by every mutator.
   --  The render layer compares this against the revision it last built a
   --  snapshot at to decide whether the cached snapshot is still current.
   --
   --  @param Model Model to inspect.
   --  @return Current change revision.
   function Revision
     (Model : Window_Model)
      return Natural;

   --  Return the window's settings revision: a counter bumped by every change
   --  to the window's live settings (Note_Settings_Changed), so the window
   --  layer can tell a window changed its settings without comparing them.
   --
   --  @param Model Model to inspect.
   --  @return Current settings revision.
   function Settings_Revision
     (Model : Window_Model)
      return Natural;

   --  Record that the window's live settings changed. Every path that writes
   --  a window's settings calls it: the settings commit, and the in-memory
   --  changes (a column resize drag) that are persisted later.
   --
   --  @param Model Window whose settings changed.
   procedure Note_Settings_Changed
     (Model : in out Window_Model);

   --  Moved by a change that only an overlay drawn from the model shows (the
   --  command palette's query, highlight and page; the settings pane's
   --  focus, values, scroll and section), and by nothing else: such a
   --  change leaves Revision, and with it the snapshot and the palette's
   --  command list, as they were. The window layer rebuilds an overlay when
   --  either moved.
   --
   --  @param Model Model to inspect.
   --  @return The overlay revision.
   function Overlay_Revision
     (Model : Window_Model)
      return Natural;

   --  Moved, with Revision, by a change the info pane shows and no other
   --  revision tracks: a selected item's details read in (extra info), an
   --  account name or the host's capabilities sampled. With the selection,
   --  rows, folder-size and settings revisions it keys the snapshot's
   --  info-pane rows, which a header-only rebuild then reuses.
   --
   --  @param Model Model to inspect.
   --  @return The info revision.
   function Info_Revision
     (Model : Window_Model)
      return Natural;

   --  Like Revision, but not moved by a change of the selection alone: the
   --  rows a view shows (names, metadata, rename fields, cut marks, order)
   --  are as they were while it holds, though which are selected may not be.
   --
   --  @param Model Model to inspect.
   --  @return The rows revision.
   function Rows_Revision
     (Model : Window_Model)
      return Natural;

   --  Moved by every change of the selection and by nothing else: with
   --  Rows_Revision, what the selected items are.
   --
   --  @param Model Model to inspect.
   --  @return The selection revision.
   function Selection_Revision
     (Model : Window_Model)
      return Natural;

   --  Moved by every change of a rename field's text or caret and by
   --  nothing else (typing, deleting, moving the caret while renaming):
   --  with Rows_Revision, what the renamed rows show. Starting or ending a
   --  rename moves Rows_Revision instead, as it changes which rows edit.
   --
   --  @param Model Model to inspect.
   --  @return The rename revision.
   function Rename_Revision
     (Model : Window_Model)
      return Natural;

   --  Moves when only a scroll offset changed (the main view, the info pane,
   --  the folder tree), which Revision does not: the snapshot's items stand,
   --  and a view refreshing its snapshot copies it with the new offsets
   --  rather than rebuilding it.
   --
   --  @param Model Model to inspect.
   --  @return The scroll revision.
   function Scroll_Revision (Model : Window_Model) return Natural;

   --  Return the generation of model state that a background listing depends
   --  on. Unlike Revision, ordinary interaction such as selection,
   --  scrolling, focus, and overlay changes does not advance this value.
   --
   --  @param Model Model to inspect.
   --  @return Current listing-context generation.
   function Listing_Revision
     (Model : Window_Model)
      return Natural;

   --  Return the generation of the displayed directory view. It advances only
   --  when the window navigates (even back to the same path), never on edits
   --  within a view, so a background result can tell "the view it started
   --  from is still on screen" apart from "nothing listing-visible changed".
   --
   --  @param Model Model to inspect.
   --  @return Current view incarnation.
   function View_Incarnation
     (Model : Window_Model)
      return Natural;

   --  Remember that a reload of the current view is still owed: a background
   --  read was discarded because the listing context moved while it ran, so
   --  its answer could not be applied. A later owed request merges with an
   --  earlier one (Force wins; a nonempty selection, by name or by path,
   --  replaces the old one).
   --
   --  @param Model Model to update.
   --  @param Force Whether the discarded read was a forced reload.
   --  @param Select_Name Item name the discarded read was asked to select.
   --  @param Select_Path Full path the discarded read was asked to select
   --  (an item a leaf name cannot single out among search results).
   procedure Note_Owed_Refresh
     (Model       : in out Window_Model;
      Force       : Boolean;
      Select_Name : String;
      Select_Path : String := "");

   --  Return whether a reload is owed for the view that is on screen now.
   --  Navigation makes an earlier debt moot, since it loads the new view.
   --
   --  @param Model Model to inspect.
   --  @return True while an owed reload is pending for this incarnation.
   function Refresh_Is_Owed
     (Model : Window_Model)
      return Boolean;

   --  @param Model Model to inspect.
   --  @return Whether the owed reload must be forced.
   function Owed_Refresh_Force
     (Model : Window_Model)
      return Boolean;

   --  @param Model Model to inspect.
   --  @return Item name the owed reload should select, or "".
   function Owed_Refresh_Selection
     (Model : Window_Model)
      return String;

   --  @param Model Model to inspect.
   --  @return Full path the owed reload should select, or "".
   function Owed_Refresh_Path
     (Model : Window_Model)
      return String;

   --  Settle any owed reload, typically because a new read was launched.
   --
   --  @param Model Model to update.
   procedure Clear_Owed_Refresh
     (Model : in out Window_Model);

   --  Return whether a transient surface currently owns window input.  Native
   --  callback paths and shell-owned continuous gestures use this common policy
   --  because they do not pass through the ordinary click/key translators.
   --
   --  @param Model Model to inspect.
   --  @return True while any menu, picker, preview, pane, palette, or paste
   --    overlay is open.
   function Input_Owning_Overlay_Is_Open
     (Model : Window_Model)
      return Boolean;

   --  The transient surfaces that own window input while open
   --  (Files.UI_Types.Input_Overlay); every model query reads that list.
   subtype Input_Overlay is Files.UI_Types.Input_Overlay;
   use all type Files.UI_Types.Input_Overlay;

   --  The overlays with their own text-entry surface.
   subtype Text_Input_Overlay is Input_Overlay range Settings_Pane_Overlay .. Command_Palette_Overlay;

   --  The overlays Escape (the close command) closes; the paste dialogs have
   --  their own way out.
   subtype Escape_Closable_Overlay is Input_Overlay range Settings_Pane_Overlay .. Tree_Pick_Overlay;

   --  The open overlay on top (the first open one of Files.UI_Types.Overlay_Stack):
   --  the one whose own controls alone still act, and the one drawn on top.
   --  Escape, the keyboard, the pointer and the window's drawing follow it.
   --
   --  @param Model Model to inspect.
   --  @param Overlay Set to the top-most open overlay when one is open.
   --  @return True when any input-owning overlay is open.
   function Topmost_Overlay (Model : Window_Model; Overlay : out Input_Overlay) return Boolean;

   --  @param Model Model to inspect.
   --  @return True when the window is wanted full screen.
   function Full_Screen (Model : Window_Model) return Boolean;

   --  The window's tabs' names, as the window layer last told them
   --  (Files.Model.Tabs.Set_Tabs).
   --
   --  @param Model Model to inspect.
   --  @return The names, in order; none in a window with no tab bar.
   function Tab_Names (Model : Window_Model) return Files.Types.String_Vectors.Vector;

   --  @param Model Model to inspect.
   --  @return Each tab's folder, in the names' order.
   function Tab_Paths (Model : Window_Model) return Files.Types.String_Vectors.Vector;

   --  @param Model Model to inspect.
   --  @return The first tab the bar shows: past 1 when the tabs do not all
   --    fit and it is scrolled.
   function First_Tab (Model : Window_Model) return Positive;

   --  @param Model Model to inspect.
   --  @return Whether its window has a closed tab to open again.
   function Can_Reopen_Tab (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @return Which tab is this model's, counted from 1; 0 in a window with no tab bar.
   function Active_Tab (Model : Window_Model) return Natural;

   --  Where the shown tab, dragged, would go if let go now
   --  (Files.Model.Tabs.Set_Drag), for the tab bar to mark.
   --
   --  @param Model Model to inspect.
   --  @return The place it would move to, counted from 1; 0 for none.
   function Tab_Drag_Target (Model : Window_Model) return Natural;

   --  @param Model Model to inspect.
   --  @return True when the shown tab, dragged, would go into a window of
   --    its own if let go now.
   function Tab_Drag_Window (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @return True when the tab dragged is another window's, which would
   --    come in at Tab_Drag_Target.
   function Tab_Drag_Joins (Model : Window_Model) return Boolean;

   --  Want the window full screen, or back in its frame; the window layer
   --  carries it out.
   --
   --  @param Model Model to update.
   --  @param Value True for full screen.
   procedure Set_Full_Screen (Model : in out Window_Model; Value : Boolean);

   --  Whether the window layer draws Overlay (the command palette or the
   --  settings pane, which it merges over the frame): it is open and nothing
   --  is open above it in Files.UI_Types.Overlay_Stack. A paste dialog, drawn in
   --  the frame, is above both; the palette is above the pane.
   --
   --  @param Model Model to inspect.
   --  @param Overlay The palette or the pane.
   --  @return True when Overlay is to be drawn.
   function Window_Overlay_Shown (Model : Window_Model; Overlay : Text_Input_Overlay) return Boolean;

   --  The overlay Escape (the close command) closes: the top-most one
   --  (Topmost_Overlay), when it is one Escape closes -- any but the paste
   --  dialogs, which have their own way out; an overlay below one of those
   --  is not closed past it.
   --
   --  @param Model Model to inspect.
   --  @param Overlay Set to that overlay when one is open.
   --  @return True when an overlay Escape closes is open.
   function Escape_Overlay (Model : Window_Model; Overlay : out Input_Overlay) return Boolean;

   --  Whether the close command (Escape unless rebound) has anything to do:
   --  an overlay it closes (Escape_Overlay), a focused text field, or a
   --  rename or new item being edited. The one rule both the command's
   --  status and running it follow.
   --
   --  @param Model Model to inspect.
   --  @return True when the close command would close or cancel something.
   function Has_Something_To_Close (Model : Window_Model) return Boolean;

   --  Close one overlay, as Escape closes it.
   --
   --  @param Model Model to update.
   --  @param Overlay The overlay to close.
   procedure Close_Overlay (Model : in out Window_Model; Overlay : Escape_Closable_Overlay);

   --  Return whether an input-owning overlay other than Except is open: what
   --  an overlay's own click handler asks so it ignores clicks while another
   --  overlay is on top of it.
   --
   --  @param Model Model to inspect.
   --  @param Except The overlay that does not count.
   --  @return True while any other input-owning overlay is open.
   function Other_Input_Owning_Overlay_Is_Open
     (Model  : Window_Model;
      Except : Input_Overlay)
      return Boolean;

   --  Whether typed characters are contained: the overlay on top
   --  (Files.UI_Types.Overlay_Stack, which keys, clicks and the wheel follow too)
   --  takes them only when it is the command palette or the settings pane with
   --  its own text field focused; any other overlay on top swallows them.
   --
   --  @param Model Model to inspect.
   --  @return True while an overlay owns input and does not take characters.
   function Character_Input_Is_Contained
     (Model : Window_Model)
      return Boolean;

   --  Whether the current directory is the trash's files directory, settled
   --  when the directory was entered (no disk access here). It is False after
   --  every directory change until Set_Current_Is_Trash settles it; see
   --  Files.Operations.Settle_Current_Is_Trash.
   --
   --  @param Model Model to inspect.
   --  @return True when the current directory is the trash.
   function Current_Is_Trash
     (Model : Window_Model)
      return Boolean;

   --  Record whether the current directory is the trash's files directory,
   --  as checked against the disk by the caller.
   --
   --  @param Model Model to update.
   --  @param Is_Trash True when the current directory is the trash.
   procedure Set_Current_Is_Trash
     (Model    : in out Window_Model;
      Is_Trash : Boolean);

   --  Return the model current path.
   --
   --  @param Model Model to inspect.
   --  @return Current directory path.
   function Current_Path
     (Model : Window_Model)
      return String;

   --  Return the last stored directory polling signature.
   --
   --  @param Model Model to inspect.
   --  @return Stored directory signature for the current path.
   function Directory_Signature_Of
     (Model : Window_Model)
      return Files.File_System_Types.Directory_Signature;

   --  Replace the stored directory polling signature.
   --
   --  @param Model Model to update.
   --  @param Signature Signature captured after loading or polling a directory.
   procedure Set_Directory_Signature
     (Model     : in out Window_Model;
      Signature : Files.File_System_Types.Directory_Signature);

   --  @param Model Model to inspect.
   --  @return The state of the git repository the folder shown lies in, as
   --    last noted (Files.File_System.Git_Marks.State_Of); "" for none.
   function Repository_State (Model : Window_Model) return String;

   --  Note the repository's state the folder's git marks are read at.
   --
   --  @param Model Model to update.
   --  @param State The state, or "".
   procedure Set_Repository_State (Model : in out Window_Model; State : String);

   --  Return the model home path.
   --
   --  @param Model Model to inspect.
   --  @return Home directory path.
   function Home_Path
     (Model : Window_Model)
      return String;

   --  Return the active view mode.
   --
   --  @param Model Model to inspect.
   --  @return Active view mode.
   function View_Mode_Of
     (Model : Window_Model)
      return Files.Preference_Types.View_Mode;

   --  Set the active view mode.
   --
   --  @param Model Model to update.
   --  @param Mode New view mode.
   procedure Set_View_Mode
     (Model : in out Window_Model;
      Mode  : Files.Preference_Types.View_Mode);

   --  Return the active item sort field.
   --
   --  @param Model Model to inspect.
   --  @return Active sort field.
   function Sort_Field_Of
     (Model : Window_Model)
      return Files.Types.Sort_Field;

   --  Return whether item sorting is ascending.
   --
   --  @param Model Model to inspect.
   --  @return True when sorting ascends by the active field.
   function Sort_Is_Ascending
     (Model : Window_Model)
      return Boolean;

   --  Select or toggle the active item sort field.
   --
   --  Selecting the current field toggles sort direction. Selecting a different
   --  field makes that field ascending.
   --
   --  @param Model Model to update.
   --  @param Field Sort field to select.
   procedure Select_Sort_Field
     (Model : in out Window_Model;
      Field : Files.Types.Sort_Field);

   --  Set the sort field and direction to absolute values and re-sort. Unlike
   --  Select_Sort_Field (which toggles direction when re-selecting the current
   --  field), this applies a known target state, for use when applying saved or
   --  persisted settings. While a sort is borrowed (Borrow_Sort) this is the
   --  one that comes back after it, and the view stays as it is.
   --
   --  @param Model Model to update.
   --  @param Field Sort field to sort by.
   --  @param Ascending True to sort ascending, False for descending.
   procedure Apply_Sort
     (Model     : in out Window_Model;
      Field     : Files.Types.Sort_Field;
      Ascending : Boolean);

   --  Sort the view as a saved search says, until the view is left, its
   --  filter cleared or another sort chosen: the window's own sort is kept
   --  meanwhile, and comes back.
   --
   --  @param Model Model to update.
   --  @param Field Sort field to sort by.
   --  @param Ascending True to sort ascending, False for descending.
   procedure Borrow_Sort
     (Model     : in out Window_Model;
      Field     : Files.Types.Sort_Field;
      Ascending : Boolean);

   --  Sort by the window's own sort again, or the largest first while the
   --  space taken up is shown; nothing while none is borrowed.
   --
   --  @param Model Model to update.
   procedure Return_Sort (Model : in out Window_Model);

   --  Put the items in order again after the folders' full sizes changed
   --  (Files.Model.Listing_Totals): only a sort by size reads them, so any
   --  other sort is left as it is.
   --
   --  @param Model Model to update.
   procedure Resort_For_Totals (Model : in out Window_Model);

   --  Put the items in order again after more was read of the listed files
   --  (Files.Model.Media_Details): only a sort by it changes anything.
   --
   --  @param Model Model to update.
   procedure Resort_For_Media (Model : in out Window_Model);

   --  Keep the items in the Details view's group order (Settings.Group_By;
   --  no grouping in other views): by band, then by the sort within a band.
   --  Keyboard and range selection walk the stored order, so grouping only
   --  in the renderer drew rows in an order Up/Down did not follow. Call it
   --  before handling input or rendering a window; it returns at once when
   --  neither the model nor the grouping inputs changed since the last call.
   --
   --  @param Model Model whose items are regrouped in place.
   --  @param Settings Settings supplying the grouping mode and color labels.
   procedure Sync_Grouping
     (Model    : in out Window_Model;
      Settings : Files.Settings.Settings_Model);

   --  The day Sync_Grouping last banded the items by (the start of today
   --  then), so band headers drawn later agree with the order across
   --  midnight; Unknown_Time before the first sync.
   --
   --  @param Model Model to query.
   --  @return The start of the day the bands are relative to.
   function Grouping_Day (Model : Window_Model) return Ada.Calendar.Time;

   --  A copy of Model in group order, for a one-off render of a model that is
   --  not updated in place.
   --
   --  @param Model Model to copy.
   --  @param Settings Settings supplying the grouping mode and color labels.
   --  @return Model after Sync_Grouping.
   function Grouped
     (Model    : Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Window_Model;

   --  Return the number of loaded directory items.
   --
   --  @param Model Model to inspect.
   --  @return Loaded item count.
   function Item_Count
     (Model : Window_Model)
      return Natural;

   --  Return the number of visible items after filtering.
   --
   --  @param Model Model to inspect.
   --  @return Visible item count.
   function Visible_Count
     (Model : Window_Model)
      return Natural;

   --  Return the number of hidden items in the folder shown, for the bottom
   --  bar: those loaded, whose simple name begins with a dot or which the
   --  host marks hidden, and those its listing left out because hidden files
   --  are not shown.
   --
   --  @param Model Model to inspect.
   --  @return Count of hidden items, shown or not.
   function Hidden_Item_Count
     (Model : Window_Model)
      return Natural;

   --  Return a visible item by one-based visible index.
   --
   --  @param Model Model to inspect.
   --  @param Visible_Index One-based visible item index.
   --  @return Directory item at Visible_Index.
   function Visible_Item
     (Model         : Window_Model;
      Visible_Index : Positive)
      return Files.Items.Directory_Item;

   --  Find a visible item by its full path in one pass over the rows.
   --
   --  @param Model Model to inspect.
   --  @param Full_Path Full path of the item to find.
   --  @return Its one-based visible index, or zero when it is not visible.
   function Visible_Index_Of
     (Model     : Window_Model;
      Full_Path : String)
      return Natural;

   --  The item index that stands for the pending create row wherever a row
   --  or a field names its item: the selection, a rename field, a visible
   --  row. No loaded item has it, and it is not zero, so a field or row that
   --  names no item (0) never matches the create row.
   Temporary_Item_Index : constant Natural := Natural'Last;

   --  One visible row: the directory item plus whether it is selected.
   type Visible_Row is record
      Item       : Files.Items.Directory_Item;
      Selected   : Boolean := False;
      --  Index into the loaded items, or Temporary_Item_Index for the pending
      --  create row. Lets a caller walking the rows skip a per-row
      --  visible-to-item scan.
      Item_Index : Natural := 0;
   end record;

   package Visible_Row_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Visible_Row);

   --  Return every visible row in display order in a single pass.
   --
   --  Equivalent to reading Visible_Item and Is_Selected over
   --  1 .. Visible_Count, but resolves the visible sequence and selection
   --  membership once (O(N)) instead of rescanning the item list per row.
   --  The sequence is the filtered items in order followed by the temporary
   --  placeholder item when one is active.
   --
   --  @param Model Model to inspect.
   --  @return Visible items in display order, each flagged selected or not.
   function Visible_Rows
     (Model : Window_Model)
      return Visible_Row_Vectors.Vector;

   --  Visit every visible row in display order, as Visible_Rows lists them,
   --  without copying the items: Item is the model's own, for the duration
   --  of the call. For a caller that reads each row once (the snapshot,
   --  type-ahead), where the copy cost more than the work.
   --
   --  @param Model Model to inspect.
   --  @param Visit Called once per row with the three below.
   --  @param Item The row's item, the model's own.
   --  @param Item_Index Its index into the loaded items; Temporary_Item_Index
   --    for the pending create row.
   --  @param Selected Whether it is selected.
   procedure For_Each_Visible_Row
     (Model : Window_Model;
      Visit : not null access procedure
        (Item : Files.Items.Directory_Item; Item_Index : Natural; Selected : Boolean));

   --  Apply changed listing settings to the items in view, in place, for a
   --  view that cannot be read again (search results): hidden items leave
   --  the view when Settings hides them and come back when it shows them
   --  (the results keep them), and with Reclassify each item's type and icon
   --  are worked out afresh from Settings' mappings (its details with them).
   --  The items are ordered by the model's sort; the selection (less what is
   --  now hidden), a rename or a new item's name in progress, the palette,
   --  Quick Look on a still-selected item, the scroll and the info pane's
   --  scroll stay, and the view still holds search results. Hidden items
   --  the search itself left out cannot come back without searching again.
   --
   --  @param Model Model to update.
   --  @param Settings The settings now in force.
   --  @param Reclassify Whether the type and icon mappings changed.
   procedure Reapply_Listing_Settings
     (Model      : in out Window_Model;
      Settings   : Files.Settings.Settings_Model;
      Reclassify : Boolean);

   --  Navigate to a directory and push the previous path onto the back navigation history.
   --
   --  @param Model Model to update.
   --  @param Directory_Path Destination directory path.
   --  @param Items Loaded directory items for the destination.
   procedure Navigate_To
     (Model          : in out Window_Model;
      Directory_Path : String;
      Items          : Files.Items.Item_Vectors.Vector);

   --  Enter the virtual recent-items view, showing Items in place of an ordinary
   --  directory listing. Entering pushes the current path onto the back
   --  navigation history so Back leaves the view. Already in the view, it does
   --  nothing: the shown view is listed again through
   --  Files.Refresh.Reinstall_Listing (Replace_Recent_Items). The current path
   --  is cleared because the view is synthetic and has no backing directory.
   --
   --  @param Model Model to update.
   --  @param Items Recent items materialized from the stored recent paths.
   procedure Navigate_Recent
     (Model : in out Window_Model;
      Items : Files.Items.Item_Vectors.Vector);

   --  Return whether back navigation is available.
   --
   --  @param Model Model to inspect.
   --  @return True when the back navigation history is not empty.
   function Can_Go_Back
     (Model : Window_Model)
      return Boolean;

   --  Return whether forward navigation is available.
   --
   --  @param Model Model to inspect.
   --  @return True when the forward navigation history is not empty.
   function Can_Go_Forward
     (Model : Window_Model)
      return Boolean;

   --  Navigate backward if the navigation history allows it.
   --
   --  @param Model Model to update.
   procedure Go_Back
     (Model : in out Window_Model);

   --  Navigate forward if the navigation history allows it.
   --
   --  @param Model Model to update.
   procedure Go_Forward
     (Model : in out Window_Model);

   --  The folder Go_Back moves to, so a caller can load it before moving.
   --
   --  @param Model Model to inspect; Can_Go_Back must hold.
   --  @return The last path of the back navigation history.
   function Back_Target (Model : Window_Model) return String
     with Pre => Can_Go_Back (Model);

   --  The folder Go_Forward moves to, so a caller can load it before moving.
   --
   --  @param Model Model to inspect; Can_Go_Forward must hold.
   --  @return The last path of the forward navigation history.
   function Forward_Target (Model : Window_Model) return String
     with Pre => Can_Go_Forward (Model);

   --  Focus the path input field.
   --
   --  @param Model Model to update.
   procedure Focus_Path_Input
     (Model : in out Window_Model);

   --  Focus the filter input field.
   --
   --  @param Model Model to update.
   procedure Focus_Filter_Input
     (Model : in out Window_Model);

   --  Focus the active rename input without changing its existing text.
   --
   --  @param Model Model to update.
   procedure Focus_Rename_Input
     (Model : in out Window_Model);

   --  Destination-picker mode driving the folder tree while the user chooses a
   --  Copy to.../Move to... target directory.
   type Tree_Pick_Mode is (Pick_None, Pick_Copy, Pick_Move);

   --  Return the current focus target.
   --
   --  @param Model Model to inspect.
   --  @return Focus target.
   function Focus
     (Model : Window_Model)
      return Files.UI_Types.Focus_Target;

   --  Return the text of the currently focused text input: the path, filter,
   --  rename, palette query, settings value or ownership field.
   --
   --  @param Model Model to inspect.
   --  @return The focused field's text, or "" when no text input is focused.
   function Focused_Text
     (Model : Window_Model)
      return String;

   --  Return the cursor position of the currently focused text input.
   --
   --  @param Model Model to inspect.
   --  @return Zero-based text cursor position, or zero when no text input is focused.
   function Text_Cursor_Position
     (Model : Window_Model)
      return Natural;

   --  Set the cursor position of the currently focused text input, which
   --  leaves nothing selected in it.
   --
   --  @param Model Model to update.
   --  @param Position Zero-based cursor position before clamping to text length.
   procedure Set_Text_Cursor_Position
     (Model    : in out Window_Model;
      Position : Natural);

   --  Move the cursor in the currently focused text input.
   --
   --  @param Model Model to update.
   --  @param Direction Left and right move to the next character boundary that way on the screen, so through
   --  right-to-left text in the opposite byte order (Guikit.Bidi.Caret_Step); up moves back and down forward.
   procedure Move_Text_Cursor
     (Model     : in out Window_Model;
      Direction : Guikit.Input.Navigation_Direction);

   --  Set path input text.
   --
   --  @param Model Model to update.
   --  @param Text New path input text.
   procedure Set_Path_Input_Text
     (Model : in out Window_Model;
      Text  : String);

   --  Return path input text.
   --
   --  @param Model Model to inspect.
   --  @return Current path input text.
   function Path_Input_Text
     (Model : Window_Model)
      return String;

   --  Commit path input using an externally validated path result.
   --
   --  @param Model Model to update.
   --  @param Result Validation result.
   --  @param Items Loaded destination items when Result is valid.
   procedure Commit_Path_Input
     (Model  : in out Window_Model;
      Result : Files.File_System_Types.Path_Result;
      Items  : Files.Items.Item_Vectors.Vector);

   --  Return whether the path input is valid.
   --
   --  @param Model Model to inspect.
   --  @return True when no validation error is active.
   function Path_Input_Is_Valid
     (Model : Window_Model)
      return Boolean;

   --  Return path input validation error key.
   --
   --  @param Model Model to inspect.
   --  @return Error key or an empty string.
   function Path_Input_Error_Key
     (Model : Window_Model)
      return String;

   --  Cancel focused text input and transient rename/create state as applicable.
   --
   --  @param Model Model to update.
   procedure Cancel_Focus_Or_Edit
     (Model : in out Window_Model);

   --  Scroll the main item view by logical text lines.
   --
   --  @param Model Model to update.
   --  @param Lines Positive values scroll down; negative values scroll up.
   procedure Scroll_Main_View
     (Model : in out Window_Model;
      Lines : Integer);

   --  Return the current main item-view scroll offset in logical text lines.
   --
   --  @param Model Model to inspect.
   --  @return Non-negative main-view scroll offset.
   function Main_View_Scroll_Lines
     (Model : Window_Model)
      return Natural;

   --  Set the main-view scroll offset directly (clamped externally by the
   --  renderer at draw time). Used by scrollbar drag-to-scroll.
   --
   --  @param Model Model to update.
   --  @param Lines New main-view scroll offset in logical text lines.
   procedure Set_Main_View_Scroll_Lines
     (Model : in out Window_Model;
      Lines : Natural);

   --  A file's SHA-256 in the info pane: not asked for, being read, read,
   --  or not readable.
   type Checksum_State is (Checksum_None, Checksum_Wanted, Checksum_Ready, Checksum_Failed);

   --  Connect to Server: nothing asked, an address being reached, or reached
   --  and its folder waiting to be opened.
   type Connection_State is (Connection_None, Connection_Wanted, Connection_Reached);

   --  What the palette lists: the commands, the applications to open the
   --  selection with, or a prompt's rows, built from what was typed.
   type Palette_Mode is (Palette_Commands, Palette_Open_With, Palette_Prompt);

   --  The prompts the palette asks: a pattern to select by, a name to
   --  rename the selection to, a server to connect to, an archive's password.
   type Prompt_Kind is (No_Prompt, Prompt_Select_Matching, Prompt_Rename_Many, Prompt_Connect_Server,
      Prompt_Save_Search, Prompt_Rename_Search, Prompt_Password, Prompt_Extract_Entry,
      Prompt_Template, Prompt_New_Password, Prompt_Encrypt, Prompt_Add_To_Archive,
      Prompt_Verify_Checksum, Prompt_Change_Date, Prompt_Resize_Pictures, Prompt_Erase,
      Prompt_Crop_Pictures, Prompt_Take_Pages, Prompt_Tree_Permissions,
      Prompt_Sound_Field, Prompt_Sound_Value, Prompt_Sync_Folders, Prompt_Note,
      Prompt_Run_Command, Prompt_Forget_Command);

   --  The prompts that ask for a new archive's password, twice.
   subtype New_Password_Prompt is Prompt_Kind range Prompt_New_Password .. Prompt_Encrypt;

   --  Clear rename, temporary item, and edit focus state after a successful commit.
   --
   --  @param Model Model to update.
   procedure Clear_Edit_State
     (Model : in out Window_Model);

   --  Replace loaded items without changing path history.
   --
   --  @param Model Model to update.
   --  @param Items New loaded item list.
   procedure Replace_Items
     (Model : in out Window_Model;
      Items : Files.Items.Item_Vectors.Vector);

   --  Replace the shown Recent view's items, in recency order, without
   --  changing path history (Files.Refresh.Reinstall_Listing's install of a
   --  Recent view listed again).
   --
   --  @param Model Model to update; it shows the Recent view.
   --  @param Items Recent items materialized from the stored recent paths.
   procedure Replace_Recent_Items
     (Model : in out Window_Model;
      Items : Files.Items.Item_Vectors.Vector);

   --  Whether a selection was set by name since the window last scrolled the
   --  selection into view: the window reveals it after the step that set it
   --  (a reload, a mouse or menu command), not only after a key.
   --
   --  @param Model Model to inspect.
   --  @return True when the selection still waits to be revealed.
   function Reveal_Is_Pending
     (Model : Window_Model)
      return Boolean;

   --  Note that the selection has been scrolled into view (or that there is
   --  nothing to reveal).
   --
   --  @param Model Model to update.
   procedure Clear_Reveal
     (Model : in out Window_Model);

   subtype Context_Menu_Target is Files.UI_Types.Context_Menu_Target;

   type Clipboard_Mode is (Clipboard_None, Clipboard_Copy, Clipboard_Cut);

   --  The one modal job a window runs at a time: shown with its progress,
   --  owning the input, cancellable. A paste (Files.Model.Pasting's
   --  execution) or an operation on a helper (Files.Job_Drivers.Operation: trash,
   --  search, undo and the rest). Files.Model.Jobs asks and ends it.
   type Foreground_Job_Kind is (No_Foreground_Job, Paste_Job, Operation_Job);

   --  Record a recoverable error key, and the path its message names.
   --
   --  @param Model Model to update.
   --  @param Error_Key Localized error key.
   --  @param Path The value of the message's {path}, or "" when it has none.
   procedure Set_Error
     (Model     : in out Window_Model;
      Error_Key : String;
      Path      : String := "");

   --  Return the last recoverable error key.
   --
   --  @param Model Model to inspect.
   --  @return Error key or an empty string.
   function Last_Error_Key
     (Model : Window_Model)
      return String;

   --  Return the path the last recoverable error's message names.
   --
   --  @param Model Model to inspect.
   --  @return The path given to Set_Error with the last error, or "".
   function Last_Error_Path
     (Model : Window_Model)
      return String;

   --  Add a second message to the error just recorded: something the user
   --  must also learn (an Undo the failed operation could not record) that
   --  is not the failure itself. The next Set_Error drops it.
   --
   --  @param Model Model to update.
   --  @param Notice_Key Localized message key, without a {path}.
   procedure Set_Error_Notice
     (Model      : in out Window_Model;
      Notice_Key : String);

   --  @param Model Model to inspect.
   --  @return The notice added to the last error, or "".
   function Last_Error_Notice
     (Model : Window_Model)
      return String;

   --  How long the bottom bar says that something was handed to its
   --  application (Note_Launch).
   Launch_Notice_Time : constant Duration := 5.0;

   --  Say that something was handed to its application: an application can
   --  take long to show its window, and until then nothing else tells the
   --  user that the double click was taken. The bottom bar says so for
   --  Launch_Notice_Time.
   --
   --  @param Model Model to update.
   --  @param Name What was opened, as the bar names it; "" for an
   --    application started on nothing.
   --  @param Now The current time.
   procedure Note_Launch
     (Model : in out Window_Model;
      Name  : String;
      Now   : Ada.Calendar.Time := Ada.Calendar.Clock);

   --  Drop the launch notice once its time is over.
   --
   --  @param Model Model to update.
   --  @param Now The current time.
   procedure Expire_Launch_Notice
     (Model : in out Window_Model;
      Now   : Ada.Calendar.Time := Ada.Calendar.Clock);

   --  @param Model Model to inspect.
   --  @return Whether a launch is being said (Note_Launch).
   function Launch_Is_Noted (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @return Whether its window shows two panes (Files.Model.Tabs.Set_Other_Pane).
   function Is_Split (Model : Window_Model) return Boolean;

   --  Say whether this host can open a folder with the administrator's
   --  rights (Hostkit.Elevation.Available): Open as Administrator is
   --  offered only then.
   --
   --  @param Model Model to update.
   --  @param Available Whether it can.
   procedure Set_Can_Elevate (Model : in out Window_Model; Available : Boolean);

   --  @param Model Model to inspect.
   --  @return Whether Open as Administrator can work here.
   function Can_Elevate (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @return The name given to Note_Launch while it is said, or "".
   function Launch_Name (Model : Window_Model) return String;

   --  Whether the key being handled is a held key's repeat: the window
   --  layer says so around each key it hands in (through the controller).
   --  A setting a repeat steps (a number field in the settings pane, a held
   --  zoom chord) then takes each step for the session only
   --  (Defer_Held_Save) and is written once the key is let go.
   --
   --  @param Model Model to update.
   --  @param Repeat True while a repeat is handled.
   procedure Note_Held_Key_Repeat (Model : in out Window_Model; Repeat : Boolean);

   --  Whether the key being handled is a repeat (Note_Held_Key_Repeat).
   --
   --  @param Model Model to inspect.
   --  @return True for a held key's repeat.
   function Held_Key_Repeats (Model : Window_Model) return Boolean;

   --  Note that a settings change made while the wheel turns or a key is
   --  held is in force for the session but not yet written: the window
   --  writes it once the wheel or the keys rest.
   --
   --  @param Model Model to update.
   procedure Defer_Held_Save (Model : in out Window_Model);

   --  Take the note Defer_Held_Save left: True once, then False until the
   --  next.
   --
   --  @param Model Model to update.
   --  @return Whether a save was deferred.
   function Take_Held_Save (Model : in out Window_Model) return Boolean;

   --  Whether a save is deferred (Defer_Held_Save), without taking it.
   --
   --  @param Model Model to inspect.
   --  @return True while one is.
   function Held_Save_Is_Deferred (Model : Window_Model) return Boolean;

private

   --  The folders opened in place, by path, each with its items.
   package Expansion_Maps is new Ada.Containers.Ordered_Maps
     (Key_Type     => UString,
      Element_Type => Files.Items.Item_Vectors.Vector,
      "<"          => Ada.Strings.Unbounded."<",
      "="          => Files.Items.Item_Vectors."=");

   --  The items again with each opened folder's items after it, a level
   --  deeper, in the model's sort (Files.Model.Expansion): the selection and
   --  the scroll are kept, edits in progress end. A folder no longer listed
   --  is closed.
   --
   --  @param Model Model whose items are laid out again.
   procedure Rebuild_Tree (Model : in out Window_Model);

   --  The next value of a revision counter: every counter below wraps from
   --  Natural'Last to 0, as its readers compare values only for equality.
   --
   --  @param Value The counter's current value.
   --  @return Its next value.
   function Bumped (Value : Natural) return Natural is
     (if Value = Natural'Last then 0 else Value + 1);

   --  Clear the destination-picker sub-mode and its captured sources.
   --
   --  @param Model Model to update.
   procedure Clear_Tree_Pick
     (Model : in out Window_Model);

   --  Return whether one input-owning overlay is open.
   --
   --  @param Model Model to inspect.
   --  @param Overlay The overlay to ask about.
   --  @return True while Overlay is open (or, for a paste, active).
   function Overlay_Is_Open
     (Model   : Window_Model;
      Overlay : Input_Overlay)
      return Boolean;

   --  Cancel temporary create-file state, and with it any rename: the
   --  temporary item owns the only rename field while it is active, and a
   --  rename of a listed item ends too (Clear_Edit_State).
   --
   --  @param Model Model to update.
   procedure Cancel_Create_File
     (Model : in out Window_Model);
   package Natural_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Natural);

   --  A single-line text field: what is typed, its caret and what is selected.
   subtype Text_Field_State is Guikit.Text_Fields.Field_State;

   --  One inline rename editor. Item_Index is a loaded-item index (1 .. last)
   --  for a real item, or Temporary_Item_Index for the temporary create item;
   --  0 names no item. Edit holds the edited name, that field's caret and
   --  what is selected in it.
   type Rename_Field is record
      Item_Index : Natural := 0;
      Edit       : Text_Field_State;
   end record;

   package Rename_Field_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Rename_Field);

   --  Cache of recursive folder-size measurements, keyed by absolute path. Holds
   --  one entry per measured selected directory so a multi-item selection can
   --  show each folder's size; pruned to the selection by
   --  Folder_Sizes.Prune_To_Selection.
   use type Files.File_System_Types.Directory_Size_Result;
   package Folder_Size_Maps is new Ada.Containers.Ordered_Maps
     (Key_Type     => UString,
      Element_Type => Files.File_System_Types.Directory_Size_Result,
      "<"          => Ada.Strings.Unbounded."<");

   --  Each selected folder and when it was listed, by path.
   package Folder_Time_Maps is new Ada.Containers.Hashed_Maps
     (Key_Type        => UString,
      Element_Type    => Ada.Calendar.Time,
      Hash            => Ada.Strings.Unbounded.Hash,
      Equivalent_Keys => Ada.Strings.Unbounded."=",
      "="             => Ada.Calendar."=");

   --  What was read of each listed picture, sound and film, by path.
   package Media_Maps is new Ada.Containers.Hashed_Maps
     (Key_Type        => UString,
      Element_Type    => Files.Media_Facts.Answer,
      Hash            => Ada.Strings.Unbounded.Hash,
      Equivalent_Keys => Ada.Strings.Unbounded."=",
      "="             => Files.Media_Facts."=");

   --  The selected folders and the selection's combined size, kept across
   --  folder-size hand-overs (Files.Model.Folder_Sizes): each hand-over then
   --  looks up only the folders it measured and moves the total by their
   --  difference, where it used to map every selected folder and the
   --  snapshot summed the whole selection again. Folders is current while
   --  the selection and rows revisions are those it was built at; the total
   --  while the folder sizes' revision is Sizes_Revision too.
   type Selected_Folders_Cache is record
      Built             : Boolean := False;
      Selection_Rev     : Natural := 0;
      Rows_Rev          : Natural := 0;
      Folders           : Folder_Time_Maps.Map;
      Total_Valid       : Boolean := False;
      Sizes_Revision    : Natural := 0;
      Total_Bytes       : Long_Long_Integer := 0;
      Unmeasured        : Natural := 0;
   end record;

   use type Files.Types.Account_Id;

   --  Resolved account names keyed by numeric id (Set_Account_Name).
   package Account_Name_Maps is new Ada.Containers.Ordered_Maps
     (Key_Type     => Files.Types.Account_Id,
      Element_Type => UString,
      "="          => Ada.Strings.Unbounded."=");

   type Account_Name_Tables is array (Files.File_System_Types.Account_Kind) of Account_Name_Maps.Map;

   --  The right-click menu: where it opened, what it was opened on, and the
   --  keyboard highlight (0 = none). Every default is the closed state.
   type Context_Menu_State is record
      Open       : Boolean := False;
      X          : Natural := 0;
      Y          : Natural := 0;
      Target     : Context_Menu_Target := Files.UI_Types.Context_Menu_None;
      Highlight  : Natural := 0;
   end record;

   --  The path bar's text field, and whether the last commit failed and
   --  why. Every default is a fresh, valid field.
   type Path_Input_State is record
      Edit  : Text_Field_State;
      Valid : Boolean := True;
      Error : UString;
   end record;

   --  The Copy to.../Move to... destination picker over the folder tree: its
   --  mode, the paths it copies or moves, the highlighted destination, and
   --  whether the picker opened the folder tree, which it then closes. Every
   --  default is the idle state.
   type Tree_Pick_State is record
      Mode         : Tree_Pick_Mode := Pick_None;
      Sources      : Files.Types.String_Vectors.Vector;
      Target       : UString;
      Opened_Panel : Boolean := False;
   end record;

   --  The not-yet-created item New File or New Folder shows while its name
   --  is edited. Every default is the state with no such item.
   type Temporary_Item_State is record
      Active       : Boolean := False;
      Is_Directory : Boolean := False;
      Name         : UString;
      --  The maps the row's type and icon are worked out by, as the listing
      --  it joins is classified (the settings' when the creation began, and
      --  again when they change: Reapply_Listing_Settings).
      Classes      : Files.File_Types.Classification;
   end record;

   --  A discarded background read whose reload is still owed, the view
   --  incarnation it is owed to, whether it must be forced, and the item it
   --  should select (by name, or by full path). Every default is the settled state.
   type Owed_Refresh_State is record
      Owed        : Boolean := False;
      Incarnation : Natural := 0;
      Forced      : Boolean := False;
      Selection   : UString;
      Path        : UString;
   end record;

   --  The info pane's owner or group field, and whether it edits the group
   --  rather than the owner. Every default is the idle field.
   type Ownership_Input_State is record
      Edit          : Text_Field_State;
      Editing_Group : Boolean := False;
   end record;

   --  The search in a preview's text: its field, whether that has the
   --  keyboard, where the text was found, and the match shown (0 = none)
   --  with the place it is at, from which an edited search goes on. Kept
   --  while the files are flipped through. Path is the file it was last made
   --  in; Reveal says the window has yet to scroll to the match shown. Every
   --  default is no search.
   type Preview_Search_State is record
      Edit    : Text_Field_State;
      Focused : Boolean := False;
      Path    : UString;
      --  The text a content search's result put in the field: the next
      --  result's takes its place, but not that of what was typed.
      Given   : UString;
      --  Whether it is a regular expression, and whether searching for it
      --  took so long that not everything was searched.
      Pattern   : Boolean := False;
      Cut_Short : Boolean := False;
      Matches : Guikit.Text_Preview.Match_Vectors.Vector;
      Current : Natural := 0;
      Place   : Guikit.Text_Preview.Match;
      Reveal  : Boolean := False;
      --  Whether a match found shows its page: not when the preview was only
      --  read again under a reader who has gone on.
      Follow  : Boolean := True;
   end record;

   --  What is selected of a preview's text (Quick_Look.Press_Text): Shown,
   --  from the piece the press chose (Held) to where it was drawn to, by
   --  Unit. A document's Line is its page. Every default is nothing.
   type Preview_Selection_State is record
      Unit  : Files.Quick_Look.Selection_Unit := Files.Quick_Look.By_Character;
      Held  : Guikit.Text_Preview.Selection;
      Shown : Guikit.Text_Preview.Selection;
   end record;

   --  The Quick Look overlay: whether it is shown, the path it previews and
   --  the content prepared for it. Every default is the closed state.
   type Quick_Look_State is record
      Open    : Boolean := False;
      Path    : UString;
      Content : Files.Quick_Look.Quick_Look_Content;
      --  The first text row shown is this many rows down.
      Scroll  : Natural := 0;
      --  As the window last measured the panel (Set_Text_Metrics): how far
      --  the text scrolls and the rows a page of it holds. 0 until measured,
      --  and for a preview that is not text or all fits.
      Max_Scroll : Natural := 0;
      Page_Rows  : Natural := 0;
      --  The preview's zoom in percent (Quick_Look.Zoom_By): 100 shows an
      --  image fitted and text at the setting's size. Kept while the
      --  files are flipped through.
      Zoom       : Positive := 100;
      --  An image at full size or zoomed past 100: the part of it shown, cut
      --  out once per zoom or scroll step.
      View       : Guikit.Shared_Bytes.Bytes;
      View_Width  : Natural := 0;
      View_Height : Natural := 0;
      --  Full size (Quick_Look.Toggle_Full_Size): the image at one image
      --  pixel to one screen pixel, decoded at its own size once asked for,
      --  the part shown being what the content box holds from Scroll_X,
      --  Scroll_Y. Kept while the files are flipped through, as the zoom is.
      Full_Size   : Boolean := False;
      --  Full_Width, Full_Height are the size it is shown at; Full's own
      --  differ while it is zoomed: a document's page until it is drawn for
      --  the zoom, any other image always. Full_Own: it is the image at its
      --  own size, not the fitted one zoomed until that is here.
      Full          : Guikit.Shared_Bytes.Bytes;
      Full_Width    : Natural := 0;
      Full_Height   : Natural := 0;
      Source_Width  : Natural := 0;
      Source_Height : Natural := 0;
      Full_Own      : Boolean := False;
      --  The longest side the fitted image was last decoded to
      --  (Quick_Look.Wanted_Image).
      Decoded_Side  : Natural := 0;
      --  The content box, as the window last measured it (Set_Box).
      Box_Width   : Natural := 0;
      Box_Height  : Natural := 0;
      Scroll_X    : Natural := 0;
      Scroll_Y    : Natural := 0;
      Search      : Preview_Search_State;
      --  A paged document at its own size or zoomed past the box: the page
      --  Full is of and the box it was drawn for, and whether the page to
      --  come is shown from its end, gone back to from the one after it.
      Full_Page       : Natural := 0;
      Full_Box_Width  : Natural := 0;
      Full_Box_Height : Natural := 0;
      From_End        : Boolean := False;
      --  Past the size a whole page is drawn at, the part of it shown, drawn
      --  sharp for the size shown: its pixels, and what they are of.
      Part            : Guikit.Shared_Bytes.Bytes;
      Part_Of         : Files.Document_Text.Page_Part;
      Part_Page       : Natural := 0;
      --  The next page, drawn ahead of being turned to: which, how large it
      --  was asked for (as Full_Box_Width), whether for scroll bars.
      Ahead           : Guikit.Shared_Bytes.Bytes;
      Ahead_Page      : Natural := 0;
      Ahead_Own       : Boolean := False;
      Ahead_Width     : Natural := 0;
      Ahead_Height    : Natural := 0;
      Ahead_Box_Width  : Natural := 0;
      Ahead_Box_Height : Natural := 0;
      --  The place in the box a zoom keeps where it is, while one is made
      --  (Quick_Look.Zoom_By's At_X, At_Y); Hold False for its middle.
      Hold            : Boolean := False;
      Hold_X          : Integer := 0;
      Hold_Y          : Integer := 0;
      --  Its text as far as a search has had it read, and whether that is
      --  all of it.
      Text        : Files.Document_Text.Page_Vectors.Vector;
      Text_Done   : Boolean := False;
      --  The text of the page shown, read for a selection where no search
      --  has read as far, and the page it is of (0 = none).
      Page_Text    : Files.Document_Text.Page_Text;
      Page_Text_Of : Natural := 0;
      Selection    : Preview_Selection_State;
      --  The file (its path and stamp) that Full, its place and Text are
      --  kept for while a refresh closes a preview's window's preview and
      --  opens it again; "" when nothing is kept.
      Kept        : UString;
   end record;

   --  The command palette overlay: whether it is shown, what it lists, the
   --  guikit component holding its query, scroll and selection, the paths
   --  and applications an Open With listing is for, and the model revision
   --  its command list was handed over at (Files.Model.Command_Palette.List),
   --  so it is built again (every command's enablement) only after a change. Every default is the closed state.
   type Command_Palette_State is record
      Open                   : Boolean := False;
      Mode                   : Palette_Mode := Palette_Commands;
      View                   : Guikit.Command_Palette.Palette;
      Open_With_Targets      : Files.Types.String_Vectors.Vector;
      Open_With_Applications : Files.Desktop_Application_Types.Application_Vectors.Vector;
      Listed_Revision        : Natural := Natural'Last;
      --  A prompt: which, and the query its rows were built for (they are
      --  built again once it changes).
      Prompt                 : Prompt_Kind := No_Prompt;
      Listed_Query           : UString;
      --  A saved search's prompt: the one it renames, and the names the
      --  others have.
      Subject                : UString;
      Taken                  : Files.Types.String_Vectors.Vector;
      --  The own commands to choose from.
      Own_Commands           : Files.Settings.Own_Command_Vectors.Vector;
      --  A password's prompt: the archives it opens, the first the one that
      --  asked, and whether the one typed before was wrong.
      Protected_Archives     : Files.Items.Item_Vectors.Vector;
      Was_Wrong              : Boolean := False;
      --  What to extract of one archive, as a path in it: the one a password
      --  is asked for, "" for all.
      Entry_Name             : UString;
      --  The prompt that asks which: the archive, the paths in it, and
      --  whether they were read, and could be.
      Archive                : Files.Items.Item_Vectors.Vector;
      Archive_Names          : Files.Types.String_Vectors.Vector;
      Names_Read             : Boolean := False;
      Names_Readable         : Boolean := False;
      --  A new file's prompt: the templates there are, and where they lie ("" for
      --  nowhere).
      Templates              : Files.Items.Item_Vectors.Vector;
      Templates_Folder       : UString;
      --  The archives the selection can be added to.
      Addable_Archives       : Files.Items.Item_Vectors.Vector;
      --  A new archive's password as first typed, until it is typed again,
      --  and whether the two differed last time.
      First_Password         : UString;
      Differed               : Boolean := False;
      --  The two folders compared, and how they differ once that is known.
      Left_Folder            : UString;
      Right_Folder           : UString;
      Is_Compared            : Boolean := False;
      Differences            : Files.Folder_Differences.Comparison;
   end record;

   --  Files handed to the desktop (Files.Model.Handover): what the host can
   --  take, and what is asked for until the window has had it done.
   type Handover_State is record
      Host      : Files.UI_Types.Handover_Offers;
      Is_Wanted : Boolean := False;
      Kind      : Files.UI_Types.Handover_Kind := Files.UI_Types.Handover_Kind'First;
      Paths     : Files.Types.String_Vectors.Vector;
      Serial    : Natural := 0;
   end record;

   --  The regexp helper: what it is at, the form that shows it, and the
   --  model revision its rows were made at. Every default is the closed state.
   type Regexp_Helper_State is record
      Open            : Boolean := False;
      Draft           : Guikit.Regexp_Builder.Draft;
      Form            : Guikit.Row_Form.Form;
      Listed          : Boolean := False;
      Listed_Revision : Natural := 0;
   end record;

   --  The sort menu over the bottom bar: whether it is shown and its keyboard
   --  highlight (0 = none). Every default is the closed state.
   type Sort_Menu_State is record
      Open      : Boolean := False;
      Highlight : Natural := 0;
   end record;

   --  The search bar under the toolbar: whether it is shown, whether one of
   --  its controls has the keyboard and which, and its open menu with the
   --  highlighted option. Every default is the closed state.
   type Search_Bar_State is record
      Open      : Boolean := False;
      Keyboard  : Boolean := False;
      Focused   : Files.Search_Bar.Control := Files.Search_Bar.Control'First;
      Menu_Open : Boolean := False;
      Menu      : Files.Search_Bar.Menu := Files.Search_Bar.Menu'First;
      Highlight : Positive := 1;
   end record;

   --  The folder-tree side panel: whether it is shown, its scroll in rows,
   --  the tree it shows, whether it holds the keyboard, and the path of its
   --  keyboard cursor. Every default is the closed, unseeded panel.
   type Tree_Panel_State is record
      Open     : Boolean := False;
      Scroll   : Natural := 0;
      Tree     : Files.Folder_Tree.Tree;
      Keyboard : Boolean := False;
      Cursor   : UString;
      --  Children are read off the UI thread (Tree_Panel.Load_In_Background):
      --  the nodes whose children are asked for and not yet in.
      Background : Boolean := False;
      Pending    : Natural_Vectors.Vector;
   end record;

   --  Inline rename: whether it is active and one field per renamed item.
   --  Every default is the idle state.
   type Rename_State is record
      Active : Boolean := False;
      Fields : Rename_Field_Vectors.Vector;
   end record;

   --  The clipboard: the paths cut or copied in this window and how, and a
   --  text the window layer is asked to put on the system clipboard. Every
   --  default is the empty clipboard.
   type Clipboard_State is record
      Paths                  : Files.Types.String_Vectors.Vector;
      Mode                   : Clipboard_Mode := Clipboard_None;
      System_Request         : UString;
      System_Request_Pending : Boolean := False;
   end record;

   --  Owner and group names resolved by the window layer, and the revision
   --  they were last sampled at (Natural'Last: never).
   type Account_Names_State is record
      Names   : Account_Name_Tables;
      Sampled : Natural := Natural'Last;
   end record;

   --  The root (volume) selector overlay: whether it is shown, the roots it
   --  lists and the highlighted one (0 = none). Every default is the closed
   --  state.
   type Root_Selector_State is record
      Open     : Boolean := False;
      Entries  : Files.File_System_Types.Root_Entry_Vectors.Vector;
      Selected : Natural := 0;
   end record;

   --  The label picker overlay: whether it is shown and its keyboard
   --  highlight. Every default is the closed state.
   type Label_Picker_State is record
      Open   : Boolean := False;
      Swatch : Positive := Files.UI_Types.Clear_Swatch;
   end record;

   --  Printing a preview (Files.Model.Printing): the dialog and the printers
   --  it chooses among, the job on its way (Not_Printable: none), and the
   --  last one with what became of it. Every default is nothing printed.
   type Printing_State is record
      Shown    : Files.Print_Types.Print_Dialog;
      Printers : Files.Print_Types.Printer_List;
      Job      : Files.Print_Types.Print_Job;
      Last     : Files.Print_Types.Print_Job;
      Outcome  : Files.Print_Types.Print_Outcome := Files.Print_Types.Print_Accepted;
   end record;

   --  A previewed music file or film played (Files.Model.Playback): which file, as it
   --  was listed, what reading it said (once Known), whether it is to be
   --  heard, how far it has got, and the number of the last order given for
   --  it. Every default is a file not read and not played.
   type Playback_State is record
      Path     : UString;
      Stamp    : UString;
      Known    : Boolean := False;
      Info     : Files.Sound_Types.Sound_Info;
      Playing  : Boolean := False;
      Failed   : Boolean := False;
      Position : Natural := 0;
      Seeks    : Natural := 0;
      --  Orders are numbered on over every file; Ordered: one was given for
      --  this.
      Count    : Natural := 0;
      Ordered  : Boolean := False;
      --  How large a film's picture is, once there is one to show.
      Film_Width  : Natural := 0;
      Film_Height : Natural := 0;
      Volume   : Files.Sound_Types.Volume_Percent := Files.Sound_Types.Full_Volume;
      --  A film's are to be shown, where it has any.
      Subtitles : Boolean := False;
      --  A song heard to its end is followed by the folder's next one.
      Plays_On  : Boolean := True;
      --  What is played again, and whether the next song is any of the folder's.
      Repeats   : Files.Sound_Types.Song_Repeat := Files.Sound_Types.No_Repeat;
      Shuffles  : Boolean := False;
      --  The songs a shuffled round has had, by path; and how many in a row
      --  could not be heard.
      Heard     : Files.Types.String_Sets.Set;
      Passed    : Natural := 0;
      --  This one is played as soon as it is known to be a sound.
      Begins    : Boolean := False;
      --  It was heard to its end, and the next one is to follow.
      Next_Due  : Boolean := False;
   end record;

   --  A loaded item's name and the same name folded for the filter.
   type Folded_Name is record
      Name   : UString;
      Folded : UString;
   end record;

   package Folded_Name_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Folded_Name);

   --  What the window layer sampled of the host (Status_Samples.Set_Host)
   --  and when; Sampled False until it did.
   type Host_Sample_State is record
      Sampled               : Boolean := False;
      Trash_Available       : Boolean := False;
      Permissions_Supported : Boolean := False;
      Ownership_Supported   : Boolean := False;
      Sampled_At            : Ada.Calendar.Time := Files.Types.Unknown_Time;
   end record;

   --  The volume-space sample and where and when it was taken; Sampled is
   --  meaningful only once Path is set. Every default is the unsampled state.
   type Volume_Sample_State is record
      Space   : Files.File_System_Types.Volume_Space;
      Path    : UString;
      Sampled : Ada.Calendar.Time;
   end record;

   --  Whether the volume of the folder Path names fold case, as the window
   --  layer asked it once for that folder. Every default is the unsampled
   --  state.
   type Name_Folding_Sample is record
      Path    : UString;
      Folding : Files.Text_Case.Path_Folding := Files.Text_Case.Ask_Each_Path;
   end record;

   --  The grouping the items are ordered by: the effective mode, the labels
   --  and day it was computed with, and whether the items have been put in
   --  band order since they were last replaced (only a new listing, a
   --  navigation or a sort moves an item; a rename keystroke, a selection or
   --  a scroll does not, so none of them walks the items again). Next_Day is
   --  the midnight Day ends at, so a pass learns the day has not turned from
   --  one clock reading. Every default is the never-synced, ungrouped state.
   type Grouping_State is record
      Mode     : Files.Preference_Types.Group_Mode := Files.Preference_Types.No_Grouping;
      Labels   : Files.Settings.Path_Label_Vectors.Vector;
      --  Labels indexed by path, matched as the folder's sampled name folding
      --  (Folding) matches them -- the index the snapshot draws the rows'
      --  labels from, so an item's band and its row's label agree.
      Index    : Files.Settings.Path_References.Path_Index;
      Folding  : Files.Text_Case.Path_Folding := Files.Text_Case.Ask_Each_Path;
      Day      : Ada.Calendar.Time := Files.Types.Unknown_Time;
      Next_Day : Ada.Calendar.Time := Files.Types.Unknown_Time;
      Banded   : Boolean := False;
   end record;

   --  The label the filter's label: term asks for, worked out by
   --  Filtering.Sync_Label from the settings.
   --
   --  @field Known Whether it was, for the filter as it is.
   --  @field Label The label, No_Label when the word names none.
   --  @field Labels The labels Index was built from.
   --  @field Index Which paths have which label, matched as Folding says.
   --  @field Folding How the folder's paths match.
   type Filter_Label_State is record
      Known   : Boolean := False;
      Label   : Files.Preference_Types.Color_Label := Files.Preference_Types.No_Label;
      Labels  : Files.Settings.Path_Label_Vectors.Vector;
      Index   : Files.Settings.Path_References.Path_Index;
      Folding : Files.Text_Case.Path_Folding := Files.Text_Case.Ask_Each_Path;
   end record;

   type Window_Model is record
      Current_Path_Value   : UString;
      Home_Path_Value      : UString;
      --  True while the synthetic recent-items view is shown. The listing then
      --  reflects the stored recent paths rather than a real directory, so
      --  editing commands gate on it exactly as they gate on the trash view.
      Recent_View_Active   : Boolean := False;
      --  What is chosen in the search bar, which with the typed text is the
      --  query and says its scope (Filtering.Search_Scope_Of), and whether
      --  the current view holds recursive search results (name or content)
      --  rather than a plain directory listing. Both reset on navigation and
      --  on Clear_Filter.
      Search_Choices        : Files.Filter_Terms.Choices;
      Search_Results_Active : Boolean := False;
      --  Whether search results leave out their hidden items: the setting
      --  applies when the rows are worked out (Support.Item_Visible_At), so the
      --  results keep the hidden matches the search found, and showing
      --  hidden files again brings them back. Reset with the search state.
      Results_Hide_Hidden   : Boolean := False;
      --  The query the search results shown answer (Note_Search_Results):
      --  what they are searched again for, whatever the filter field holds
      --  since. Reset with the search state.
      Search_Query          : UString;
      --  The search is still going on: the background read (Refresh_Job) is
      --  the helper looking, and what it finds is added to the results.
      Search_Running        : Boolean := False;
      --  How many of the helper's batches of finds were added (Add_Found).
      Search_Batches        : Natural := 0;
      --  It was ended before it had looked everywhere: the results are what
      --  it had found, and are not searched for again on their own.
      Search_Stopped        : Boolean := False;
      --  How many files and folders it looked at (Note_Looked_At).
      Search_Looked_At      : Natural := 0;
      --  The results as they were found, for reading them again
      --  (Filtering.Keep_Results).
      Search_Kept           : Files.Items.Item_Vectors.Vector;
      --  Paths opened since the last drain, awaiting fold into the persisted
      --  recent list by the interaction layer (see Note_Recent_Open).
      Recent_Open_Queue    : Files.Types.String_Vectors.Vector;
      --  Renames and moves since the last drain, awaiting the interaction
      --  layer so labels, favorites and recent paths follow (Note_Path_Move).
      Path_Move_Queue      : Files.Types.Path_Move_Vectors.Vector;
      Items                : Files.Items.Item_Vectors.Vector;
      Directory_Signature  : Files.File_System_Types.Directory_Signature;
      --  The filter bar's query and caret.
      Filter               : Text_Field_State;
      --  What the typed text and the choices ask of the folder's items: its
      --  words, and its terms besides (size>10M, type:image), read once a
      --  keystroke.
      Filter_Terms_Value   : Files.Filter_Terms.Terms;
      Filter_Label         : Filter_Label_State;
      Type_Ahead_Buffer_Value : UString;
      Selected_Item_Index  : Natural := 0;
      Selected_Item_Indexes : Natural_Vectors.Vector;
      --  The item a shift-extended range grows from (Range_Anchor): set by a
      --  plain or Ctrl selection and by a cursor move, kept by a range. A
      --  path, so a reload or a resort cannot turn it into another item.
      Range_Anchor_Path    : UString;
      --  The anchor's item index when it was noted (kept through a resort):
      --  checked against the path, it finds the anchor's row without a
      --  search of the items on every shift-extend. 0: search by path.
      Range_Anchor_Item    : Natural := 0;
      --  The keyboard cursor while it stands apart from the selection
      --  (Files.Model.Selection.Move_Cursor): its item and that item's path,
      --  0 and "" while the cursor is the primary selection. Any change of
      --  the selection ends it (Support.Touch_Selection).
      Cursor_Item          : Natural := 0;
      Cursor_Path          : UString;
      --  The visible rows, worked out once per listing, filter and search
      --  (Support.Invalidate_Visible at every write of those): which item each
      --  visible row is, and each item's row (0: hidden), so a visible-index
      --  lookup does not walk the items.
      Visible_Cache_Valid : Boolean := False;
      --  Moved each time the map is built again, so a caller holding rows
      --  worked out from it can tell they still stand.
      Visible_Generation  : Natural := 0;
      Visible_Items       : Natural_Vectors.Vector;
      Item_Visible_Rows   : Natural_Vectors.Vector;
      --  Each item's name folded (Files.Text_Case.Fold_Case) for the filter,
      --  by item index, with the name it was folded from: a name that no
      --  longer matches is folded again, so the map needs no invalidation of
      --  its own. Only names that are not ASCII are kept; ASCII ones match in
      --  place. Without it a filter keystroke folded every such name again.
      Folded_Names        : Folded_Name_Vectors.Vector;
      --  Hidden items among all loaded ones, counted with the map.
      Hidden_Items        : Natural := 0;
      --  Moved by scrolling alone (Scroll_Revision), apart from Revision:
      --  a scroll changes three numbers of the snapshot, not its items.
      Scroll_Revision_Value : Natural := 0;
      Selection_Columns   : Positive := 1;
      Selection_Page_Rows_Value : Positive := 10;
      --  Set by Select_By_Name, cleared once the window revealed it.
      Reveal_Pending : Boolean := False;
      View_Value           : Files.Preference_Types.View_Mode := Files.Preference_Types.Small_Icons;
      Sort_Field_Value     : Files.Types.Sort_Field := Files.Types.Sort_Name;
      Sort_Ascending       : Boolean := True;
      --  The window's own sort while a saved search's is used (Borrow_Sort).
      Sort_Is_Borrowed     : Boolean := False;
      --  Every row shows what share of the folder it takes up, the largest
      --  first (Listing_Totals.Show_Space); kept as other folders are opened.
      Space_Shown          : Boolean := False;
      Own_Sort_Field       : Files.Types.Sort_Field := Files.Types.Sort_Name;
      Own_Sort_Ascending   : Boolean := True;
      Sort_Menu            : Sort_Menu_State;
      Search_Bar           : Search_Bar_State;
      --  The navigation history (Go_Back, Go_Forward); the undo history is
      --  History below.
      Back_History         : Files.Types.String_Vectors.Vector;
      Forward_History      : Files.Types.String_Vectors.Vector;
      Focus_Value          : Files.UI_Types.Focus_Target := Files.UI_Types.Focus_None;
      Path_Input           : Path_Input_State;
      Info_Pane_Open       : Boolean := False;
      Settings_Pane_Open   : Boolean := False;
      --  The window is the settings' own: it shows the pane and nothing
      --  else (Settings_Pane.Make_Window).
      Settings_Window      : Boolean := False;
      --  The window is a preview's own: it shows the Quick Look panel and
      --  nothing else (Quick_Look.Detach), opened from the folder kept
      --  here. Opening a folder from it makes it a browser window.
      Preview_Window       : Boolean := False;
      Preview_Origin       : UString;
      --  The preview goes on to the next picture by itself
      --  (Quick_Look.Set_Slideshow), the one shown since this time.
      Slideshow            : Boolean := False;
      Slide_Since          : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
      --  The work of an Extract Text command whose window is not open yet
      --  (Quick_Look.Ask_Text_Window).
      Text_Work            : UString;
      --  The window is wanted full screen (Toggle_Full_Screen); the window
      --  layer makes it so.
      Full_Screen_Value    : Boolean := False;
      --  What the window layer is asked to do with windows and tabs, one
      --  request at a time (Files.Model.Tabs), and the window's tabs as it
      --  last told the model: their names, and which is this model's.
      Window_Request_Kind  : Natural := 0;
      Window_Request_Path  : UString;
      Window_Request_Tab   : Natural := 0;
      Window_Request_To    : Natural := 0;
      Window_Request_X     : Natural := 0;
      Split_Value          : Boolean := False;
      Other_Pane_Value     : UString;
      Window_Request_Y     : Natural := 0;
      Tab_Names            : Files.Types.String_Vectors.Vector;
      Tab_Paths            : Files.Types.String_Vectors.Vector;
      First_Tab_Value      : Positive := 1;
      Can_Reopen_Tab_Value : Boolean := False;
      Active_Tab_Value     : Natural := 0;
      Tab_Drag_Target_Value : Natural := 0;
      Tab_Drag_Window_Value : Boolean := False;
      Tab_Drag_Joins_Value  : Boolean := False;
      Settings_Draft_Value : Files.Settings.Settings_Draft;
      --  The settings as saved: what the pane opened on, or what was saved
      --  since (Settings_Pane.Saved_Of).
      Settings_Saved_Value : Files.Settings.Settings_Model;
      Settings_Panel_View  : Guikit.Settings_Panel.Panel;
      Ownership_Input      : Ownership_Input_State;
      Info_Pane_Scroll     : Natural := 0;
      --  The SHA-256 asked for (Info_Pane.Request_Checksum): of which file,
      --  as it was listed then, how far, and the digits once read.
      Checksum_Item        : Files.Items.Directory_Item;
      Checksum_Status      : Checksum_State := Checksum_None;
      Checksum_Value       : UString;
      Checksum_Expected    : UString;
      --  The server asked for (Network.Request_Connection), how far, and the
      --  folder it was reached at; the servers connected to before, freshest
      --  first, and whether they must be read again.
      Connection_Address   : UString;
      Connection_Status    : Connection_State := Connection_None;
      Connection_Folder    : UString;
      Known_Servers_Value  : Files.Types.String_Vectors.Vector;
      Known_Servers_Stale  : Boolean := True;
      Main_View_Scroll     : Natural := 0;
      --  A held key is repeating (Note_Held_Key_Repeat), and a settings
      --  change made while it repeats or the wheel turns is in force but not
      --  yet written (Defer_Held_Save).
      Held_Key_Repeating   : Boolean := False;
      Held_Save_Deferred   : Boolean := False;
      Root_Selector        : Root_Selector_State;
      Tree_Panel           : Tree_Panel_State;
      Tree_Pick               : Tree_Pick_State;
      Command_Palette          : Command_Palette_State;
      Regexp_Helper            : Regexp_Helper_State;
      Quick_Look               : Quick_Look_State;
      Label_Picker             : Label_Picker_State;
      Printing                 : Printing_State;
      Handover                 : Handover_State;
      Playback                 : Playback_State;
      Rename                   : Rename_State;
      Temporary            : Temporary_Item_State;
      Last_Error           : UString;
      Last_Error_Path_Value : UString;
      Last_Error_Notice_Key : UString;
      Launch_Noted          : Boolean := False;
      Can_Elevate_Value     : Boolean := False;
      Launch_Name_Value     : UString;
      Launch_Until          : Ada.Calendar.Time := Ada.Calendar.Time_Of (1901, 1, 1);
      Clipboard             : Clipboard_State;
      History               : Files.Undo.History.Undo_History_State;
      Folder_Sizes            : Folder_Size_Maps.Map;
      --  Moves with every change to Folder_Sizes (Support.Note_Folder_Sizes):
      --  what a selection's total, kept across builds, is keyed on.
      Folder_Sizes_Revision   : Natural := 0;
      --  The selected folder being measured and its bytes counted so far
      --  (0: none known): what the selection's total shows grow until the
      --  measurement itself arrives (Folder_Sizes.Note_Progress).
      Folder_Progress_Path    : UString;
      Folder_Progress_Bytes   : Long_Long_Integer := 0;
      Selected_Folders        : Selected_Folders_Cache;
      Folder_Scan             : Files.Folder_Size.Session;
      --  Every listed folder's full size, while the status bar's totals mode
      --  is on (Files.Model.Listing_Totals): the sizes measured, by path;
      --  the folders listed and when, as last targeted; the folder being
      --  counted and its bytes so far (0: none known); and what the targets
      --  were set for, so a poll asks for nothing while that stands.
      Listing_Totals          : Folder_Size_Maps.Map;
      Listing_Folders         : Folder_Time_Maps.Map;
      Listing_Totals_Revision : Natural := 0;
      Listing_Progress_Path   : UString;
      Listing_Progress_Bytes  : Long_Long_Integer := 0;
      Listing_Targeted        : Boolean := False;
      Listing_Wanted          : Boolean := False;
      Listing_Rows_Revision   : Natural := 0;
      Listing_Scan            : Files.Folder_Size.Session;
      --  What the Details list's media columns show (Files.Model.Media_Details):
      --  what was read, by path; the files being read; whether the listing of
      --  Media_Rows_Revision is read to its end.
      Media_Known             : Media_Maps.Map;
      Media_Batch             : Files.Media_Facts.Target_Vectors.Vector;
      Media_Settled           : Boolean := False;
      Media_Rows_Revision     : Natural := Natural'Last;
      Media_Details_Revision  : Natural := 0;
      Context_Menu                  : Context_Menu_State;
      Paste_Conflict                : Files.Paste_States.Conflict_State;
      Background_Transfers_Value    : Boolean := False;
      Paste_Exec_Job                 : Files.Jobs.Process.Session;
      Foreground_Kind               : Foreground_Job_Kind := No_Foreground_Job;
      --  Whether the modal job waits (Files.Model.Jobs.Set_Paused).
      Foreground_Paused             : Boolean := False;
      --  The pastes that begin once the modal job has ended, in order.
      Waiting_Pastes                : Files.Paste_States.Waiting_Vectors.Vector;
      Operation_Job                 : Files.Jobs.Process.Session;
      --  Defer_Operation_Merge's wait for the job's journal.
      Operation_Merge_Deferred      : Boolean := False;
      Operation_Merge_Deadline      : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
      --  The folder the modal operation runs in, for its progress.
      Operation_Name                : UString;
      Refresh_Job                   : Files.Jobs.Process.Session;
      Operation_Label_Key           : UString;
      Paste_Exec                    : Files.Paste_States.Execution_State;
      --  Monotonic change counter bumped by every model mutator. The render
      --  layer caches the value it built a snapshot at and rebuilds only when it
      --  differs, so snapshot invalidation follows the model automatically
      --  rather than relying on each call site to remember.
      Revision_Value : Natural := 0;
      --  Bumped by every change to the window's live settings
      --  (Note_Settings_Changed), apart from Revision_Value: settings live
      --  outside the model, and the snapshot follows them on its own.
      Settings_Revision_Value : Natural := 0;
      --  Bumped with Revision_Value by every mutator except those that move
      --  only the selection (Support.Touch_Selection): while it holds, a view
      --  snapshot's rows are still right but for their selected flags.
      Rows_Revision_Value : Natural := 0;
      --  See Overlay_Revision.
      Overlay_Revision_Value : Natural := 0;
      --  See Info_Revision.
      Info_Revision_Value : Natural := 0;
      --  Bumped with Revision_Value by every change of the selection.
      Selection_Revision_Value : Natural := 0;
      --  Bumped with Revision_Value by every change of a rename field's text
      --  or caret alone (Support.Touch_Rename).
      Rename_Revision_Value : Natural := 0;
      --  Whether a selected item is an archive (Selection.Has_Archive), and
      --  the selection and rows revisions it was worked out at: the Extract
      --  command's status is asked on every snapshot, and after a Select All
      --  of a large folder walked the whole selection each time. A cache
      --  filled through a constant view, like the visible-row map.
      Archive_Memo_Selection : Natural := Natural'Last;
      Archive_Memo_Rows      : Natural := Natural'Last;
      Archive_Memo_Value     : Boolean := False;
      --  What the window layer sampled of the host (Status_Samples.Set_Host).
      Host_Sample : Host_Sample_State;
      --  The volume-space sample (Set_Volume_Space).
      Volume_Sample : Volume_Sample_State;
      --  How the current folder's paths are matched (Set_Name_Folding).
      Name_Folding : Name_Folding_Sample;
      Account_Names         : Account_Names_State;
      --  The grouping the items are ordered by (Sync_Grouping).
      Grouping : Grouping_State;
      --  The folders opened in place in the Details list
      --  (Files.Model.Expansion), each with its items as last listed; the
      --  items follow their folder in Items, a level deeper. Emptied when the
      --  view leaves the folder, groups its items or shows icons.
      Expanded          : Expansion_Maps.Map;
      --  How the opened folders are listed again with the folder shown.
      Expansion_Classes : Files.File_Types.Classification;
      Expansion_Options : Files.Types.Listing_Options;
      --  Narrower generation that rejects stale background directory reads
      --  without treating harmless interaction as a listing-context change.
      Listing_Revision_Value : Natural := 0;
      --  Where Files.Model.Thumbnails.Attach_Ready looks next for a
      --  thumbnail made since the listing (a loaded-item index).
      Thumbnail_Scan_Next : Natural := 0;
      --  Generation of the displayed view; advanced only by navigation.
      View_Incarnation_Value : Natural := 0;
      Current_Is_Trash_Value : Boolean := False;
      --  A reload still owed (Note_Owed_Refresh).
      Owed_Refresh            : Owed_Refresh_State;
      --  Repository_State.
      Repository_State_Value  : UString;
   end record;
   --  Reorder the stored items to match the model's current sort field and
   --  direction. Keyboard navigation walks the stored item order, so it must be
   --  identical to the displayed order the renderer sorts with -- otherwise a
   --  descending sort makes Up/Down move against the visible order. Selection
   --  and rename targets are index-based, so they are re-established by item
   --  identity (full path) after the reorder.
   --
   --  Under a grouping (Sync_Grouping) the sorted items are then stably
   --  partitioned into bands, matching the drawn order.
   --
   --  @param Model Model whose items are re-sorted in place.
   --  @param Field_Sort False to keep the current order and only regroup it,
   --    which does nothing while the items are still in band order.
   --  @param Recency When not empty (with Field_Sort False), the items are
   --    first put back in this path order (the Recent view's recency, which
   --    an earlier grouping partitioned), items it does not name after them
   --    in their current order, and then regrouped.
   procedure Resort_Items
     (Model      : in out Window_Model;
      Field_Sort : Boolean := True;
      Recency    : Files.Types.String_Vectors.Vector := Files.Types.String_Vectors.Empty_Vector);

end Files.Model;
