with Files.Preference_Types;
with Files.Print_Types;
with Ada.Calendar;
with Ada.Containers;
with Ada.Containers.Hashed_Maps;
with Ada.Containers.Vectors;

with Files.Breadcrumbs;
with Files.Commands;
with Files.File_Types;
with Files.Filter_Terms;
with Files.Folder_Tree;
with Files.Icon_Themes;
with Files.Items;
with Files.File_System_Types;
with Guikit.Shared_Bytes;
with Guikit.Draw;
with Guikit.Item_Grid;
with Guikit.Layout;
with Guikit.Text_Lines;
with Guikit.Text_Preview;
with Files.Media_Facts;
with Files.Model;
with Files.Quick_Look;
with Files.Sound_Types;
with Files.Search_Bar;
with Files.Settings;
with Files.Types;
with Files.UI_Types;

--  Immutable render snapshots and the frame commands built from them. Where
--  things lie is worked out in Files.Rendering.Layouts, hit-tested in
--  Files.Rendering.Hit, and text is rasterized by Files.Rendering.Text.
package Files.Rendering is
   subtype UString is Files.Types.UString;

   --  The decoded thumbnail RGBA, wrapped so it takes no part in Item_Snapshot
   --  equality (its "=" is always True). Two snapshots that differ only in
   --  thumbnail pixels compare equal, so the per-frame frame-cache check no
   --  longer walks every pixel of every item. This is safe: a real thumbnail
   --  change also changes the item's Modified_Time or Size (which ARE compared),
   --  and thumbnails only (re)load on a directory re-listing.
   type Thumbnail_Bitmap is record
      Pixels : Guikit.Shared_Bytes.Bytes;
   end record;
   overriding function "=" (Left, Right : Thumbnail_Bitmap) return Boolean;

   type Item_Snapshot is record
      Name               : UString;
      --  The item's path: what a click on a frame older than the listing is
      --  matched by (a name repeats across folders and in search results).
      Full_Path          : UString;
      Filetype           : UString;
      Filetype_Detail    : UString;
      --  The icon, resolved once when the snapshot is built; drawing does not
      --  decide it again.
      Icon               : Files.File_Types.Icon_Kind := Files.File_Types.Unknown_Icon;
      Kind               : Files.Types.Item_Kind := Files.Types.Unknown_Item;
      Size_Available     : Boolean := False;
      Size               : Long_Long_Integer := 0;
      Creation_Available : Boolean := False;
      Creation_Time      : Ada.Calendar.Time := Files.Types.Unknown_Time;
      Modified_Available : Boolean := False;
      Modified_Time      : Ada.Calendar.Time := Files.Types.Unknown_Time;
      Permissions        : UString;
      Thumbnail_Available : Boolean := False;
      Thumbnail_Path      : UString;
      Thumbnail_Width     : Natural := 0;
      Thumbnail_Height    : Natural := 0;
      Thumbnail           : Thumbnail_Bitmap;
      Metadata_Error     : Boolean := False;
      Error_Key          : UString;
      Selected           : Boolean := False;
      Visible_Index      : Natural := 0;
      Cut_Pending        : Boolean := False;
      Renaming           : Boolean := False;
      Rename_Value       : UString;
      Rename_Cursor      : Natural := 0;
      --  The other end of the rename field's selected text, a byte offset;
      --  Rename_Cursor, or the default, when nothing is selected.
      Rename_Anchor      : Natural := Guikit.Item_Grid.No_Text_Selection;
      --  Non-selectable grouping band header inserted into the detail list when
      --  grouping is active. Group_Label carries the localized band caption and
      --  Visible_Index stays zero so hit-testing never resolves it to an item.
      Is_Group_Header    : Boolean := False;
      Group_Label        : UString;
      --  True when this item's full path is a stored favorite. Drives the
      --  small star indicator drawn over the item's icon in every view mode.
      Is_Favorite        : Boolean := False;
      --  The item's color label (tag). Drives the small colored dot drawn in a
      --  corner of the icon; No_Label draws nothing.
      Label              : Files.Preference_Types.Color_Label := Files.Preference_Types.No_Label;
      --  A folder's full size (all it holds), while the status bar's totals
      --  mode is on: what its size cell then shows.
      Total_State        : Files.Types.Folder_Total_State := Files.Types.Total_Not_Shown;
      Total_Bytes        : Long_Long_Integer := 0;
      --  What the media columns show of it, once read.
      Media              : Files.Media_Facts.Facts;
      --  Its git state: a small lettered tab at the icon's bottom-left.
      Git                : Files.Types.Git_Mark := Files.Types.No_Git_Mark;
      --  How deep it is in the Details list's tree (Files.Model.Expansion),
      --  and, a folder, whether it is open in place there.
      Depth              : Natural := 0;
      Folder_Open        : Boolean := False;
      --  Where a content search found something in it.
      Found              : Files.Types.Text_Place;
      --  The folder a search result is in, from the folder searched on.
      Folder             : UString;
   end record;

   package Item_Snapshot_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Item_Snapshot);

   package Row_Index_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Positive);

   --  @param Index An item index.
   --  @return Its hash.
   function Hash_Item_Index (Index : Natural) return Ada.Containers.Hash_Type is
     (Ada.Containers.Hash_Type'Mod (Index));

   --  The visible index of the row each rename field is drawn in, by the
   --  field's item index, so a rename keystroke patches those rows alone.
   package Renamed_Row_Maps is new Ada.Containers.Hashed_Maps
     (Key_Type        => Natural,
      Element_Type    => Positive,
      Hash            => Hash_Item_Index,
      Equivalent_Keys => "=");

   --  Where the info pane's SHA-256 of an item stands: none asked for, being
   --  read, read, or not readable.
   type Checksum_Display is (No_Checksum, Checksum_Reading, Checksum_Read, Checksum_Unreadable);

   --  One selected item as the info pane shows it: the item itself (its
   --  name, type and every metadata field the listing read, so a field the
   --  item gains reaches the pane with no copy to extend), its folder size
   --  when measured, and what the pane adds -- owner and group names, the
   --  ownership edit in progress and the type's details.
   type Info_Snapshot is record
      Item               : Files.Items.Directory_Item;
      Owner_Name         : UString;
      Group_Name         : UString;
      Owner_Editing      : Boolean := False;
      Group_Editing      : Boolean := False;
      Ownership_Buffer   : UString;
      Is_Directory       : Boolean := False;
      --  Measured (Available) only for a folder whose size the window has.
      Folder_Size        : Files.File_System_Types.Directory_Size_Result;
      Filetype_Detail    : UString;
      Filetype_Extra     : UString;
      --  What was written about it (Settings' notes).
      Note               : UString;
      --  Its SHA-256, once asked for (Compute Checksum), and the digits.
      Checksum           : Checksum_Display := No_Checksum;
      Checksum_Hex       : UString;
      --  The checksum it should have, when it was asked to be compared.
      Checksum_Expected  : UString;
   end record;

   package Info_Snapshot_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Info_Snapshot);

   --  One coalesced info-pane section for a multi-item selection: a single field
   --  label plus the per-item display values (one entry per selected item, in
   --  order, with placeholders already filled for items the field omits).
   package Info_Value_Vectors renames Files.Types.String_Vectors;

   type Coalesced_Section is record
      Key    : UString;
      Values : Info_Value_Vectors.Vector;
   end record;

   package Coalesced_Section_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Coalesced_Section);

   type Command_Enablement_Array is array (Files.Commands.Registered_Command_Id) of Boolean;

   --  One volume root the root selector lists: its full path and the label
   --  the selector shows for it.
   --  Icon is a folder's for every root but a favorite that names a file,
   --  which has the icon the listing gives that file. A favorite is marked by
   --  the star over its icon, so its Label is the name alone.
   type Root_Row is record
      Path  : UString;
      Label : UString;
      Icon  : Files.File_Types.Icon_Kind := Files.File_Types.Folder_Icon;
      Is_Favorite : Boolean := False;
      --  A saved search, which has its own icon.
      Is_Search   : Boolean := False;
   end record;

   package Root_Row_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Root_Row);

   --  Resumable paste progress: open while a long copy/move is in flight,
   --  showing Done/Total, the current item name, and a Cancel button. A
   --  background operation names itself with Operation_Label instead of the
   --  copy or move verb. Every default is the closed state.
   type Paste_Progress_Snapshot is record
      Open            : Boolean := False;
      Done            : Natural := 0;
      Total           : Natural := 0;
      Name            : UString;
      Moving          : Boolean := False;
      --  What is copied is read back and compared.
      Checked         : Boolean := False;
      Operation_Label : UString;
      --  It waits (the button goes on with it), and how many copies follow it.
      Paused          : Boolean := False;
      Waiting         : Natural := 0;
      --  Bytes copied, of how many in all, and how many a second; 0 where
      --  that is not known.
      Copied          : Long_Long_Integer := 0;
      Bytes_Total     : Long_Long_Integer := 0;
      Bytes_A_Second  : Long_Long_Integer := 0;
   end record;

   --  The sound bar of a music file's preview (Files.Model.Playback), times
   --  in milliseconds. Message: why it is not heard, as words.
   type Sound_Bar_Snapshot is record
      Shown    : Boolean := False;
      Can_Play : Boolean := False;
      Playing  : Boolean := False;
      Position : Natural := 0;
      --  0 while unknown: there is then no moving in it.
      Length   : Natural := 0;
      Volume   : Files.Sound_Types.Volume_Percent := Files.Sound_Types.Full_Volume;
      Message  : UString;
      --  The switch beside its play button, and whether it is on.
      Switch    : Files.Sound_Types.Sound_Switch := Files.Sound_Types.No_Switch;
      Switch_On : Boolean := False;
      --  A song's two more.
      Repeats   : Files.Sound_Types.Song_Repeat := Files.Sound_Types.No_Repeat;
      Shuffles  : Boolean := False;
   end record;

   --  Quick Look preview overlay: open when previewing a single selected item.
   --  Kind selects the body (scaled image, capped text lines, or the metadata
   --  info card). Image_* carry the decoded preview pixels (or the item's
   --  thumbnail) the renderer scales to fit; when they are empty the image
   --  body shows a localized empty-preview message. Every default is the
   --  closed state.
   type Quick_Look_Snapshot is record
      Open           : Boolean := False;
      Kind           : Files.Quick_Look.Content_Kind := Files.Quick_Look.Info_Content;
      Name           : UString;
      Filetype       : UString;
      Icon           : Files.File_Types.Icon_Kind := Files.File_Types.Unknown_Icon;
      Size_Available : Boolean := False;
      Size           : Long_Long_Integer := 0;
      Text_Lines     : Guikit.Text_Lines.List;
      --  The first one's number in the file.
      First_Line     : Positive := 1;
      Text_Truncated : Boolean := False;
      --  Text lines above the first one shown.
      Text_Scroll    : Natural := 0;
      Image_Width    : Natural := 0;
      Image_Height   : Natural := 0;
      Image_Pixels   : Guikit.Shared_Bytes.Bytes;
      --  They are the item's thumbnail, until the preview is read.
      Image_Stands_In : Boolean := False;
      --  The preview's zoom in percent: below 100 an image is drawn that
      --  much smaller than fitted; past 100 the pixels above are already
      --  the part shown.
      Zoom           : Positive := 100;
      --  The zoom as the bottom bar of the preview's own window shows it,
      --  and what of it the text is drawn at (Preview_Line_Height).
      Zoom_Shown     : Positive := 100;
      Text_Zoom      : Positive := 100;
      --  Full size: the button's state, and once the image at its own
      --  size is here, the pixels above are its part shown, drawn at their
      --  own size, at Scroll_X, Scroll_Y of Full_Width x Full_Height.
      Full_Size      : Boolean := False;
      --  The window is full screen: the Full screen button is pressed in.
      Full_Screen    : Boolean := False;
      Full_Width     : Natural := 0;
      Full_Height    : Natural := 0;
      Scroll_X       : Natural := 0;
      Scroll_Y       : Natural := 0;
      --  Whether there is a page before and after the one shown: a book's
      --  cover and text are turned as a document's pages.
      Can_Turn_Back  : Boolean := False;
      Can_Turn_On    : Boolean := False;
      --  Whether a text's lines have their numbers beside them.
      Numbered       : Boolean := True;
      --  A text preview in a window of its own has a search field in its
      --  toolbar: what is searched for, where it was found, and which match
      --  is shown (0 = none).
      Searchable     : Boolean := False;
      Search_Text    : UString;
      Matches        : Guikit.Text_Preview.Match_Vectors.Vector;
      Current_Match  : Natural := 0;
      --  It is a regular expression.
      Search_Pattern : Boolean := False;
      --  More may be found: the document is still being read, or the
      --  expression took too long.
      Search_Goes_On : Boolean := False;
      --  What is selected of a text (a document's page has it marked).
      Selected       : Guikit.Text_Preview.Selection;
      --  A paged document's page shown, of how many; 0 for any other item
      --  and until the document is read. Drawn_To_Size: the pixels above are
      --  a page drawn as large as it is to be shown, once it is drawn for the
      --  zoom.
      Page           : Natural := 0;
      Page_Count     : Natural := 0;
      Drawn_To_Size  : Boolean := False;
      --  Whether it can be printed now, and what became of its last print
      --  job, as words for the bottom bar: "" when there was none.
      Printable      : Boolean := False;
      Print_Message  : UString;
      Print_Failed   : Boolean := False;
      --  How large the content is, as words for the bottom bar: a text's
      --  lines or an image's size in pixels; "" when unknown.
      Extent         : UString;
      --  A music file's sound bar.
      Sound          : Sound_Bar_Snapshot;
      --  How large the picture of a film is that the window has to show; its
      --  pixels are the window's, which change many times a second. 0 when none.
      Film_Width     : Natural := 0;
      Film_Height    : Natural := 0;
   end record;

   --  What a snapshot's info-pane rows (Selected_Info, Info_Sections and
   --  the two editable flags) were built from. A build that keeps the rows
   --  keeps those too while every part is as it was, so a header change
   --  (a folder-size tick, a palette keystroke) with the pane open over a
   --  large selection formats nothing again. Built False: nothing kept.
   type Info_Pane_Key is record
      Built     : Boolean := False;
      Selection : Natural := 0;
      Rows      : Natural := 0;
      Sizes     : Natural := 0;
      Settings  : Natural := 0;
      Info      : Natural := 0;
      Now       : Ada.Calendar.Time := Files.Types.Unknown_Time;
      Open      : Boolean := False;
      In_Trash  : Boolean := False;
   end record;

   type View_Snapshot is record
      --  The start of the wall-clock minute the snapshot shows the folder
      --  at: the "now" every relative time in it is drawn against, so a
      --  frame is a function of its snapshot and two snapshots built within
      --  a minute agree (Files.Application.Snapshot_Slots rebuilds when it moves on).
      Now                  : Ada.Calendar.Time := Files.Types.Unknown_Time;
      Current_Path         : UString;
      --  True when Current_Path is a stored favorite. Drives the filled versus
      --  empty star drawn at the left of the path bar.
      Current_Path_Is_Favorite : Boolean := False;
      --  True while the virtual recent-items view is shown, so the empty-state
      --  message reads as an empty recent list rather than an empty directory.
      In_Recent_View       : Boolean := False;
      --  True while the trash is shown: the right-click menus then offer what
      --  works on trashed items (restore, delete for good, empty the trash)
      --  in place of what does not.
      In_Trash_View        : Boolean := False;
      --  True when the selection is two files: an item's right-click menu
      --  then offers Compare.
      Two_Files_Selected   : Boolean := False;
      --  True when the selection is one folder: an item's right-click menu
      --  then offers opening it in a new tab or window.
      One_Folder_Selected  : Boolean := False;
      --  True when more than one item is selected: an item's right-click
      --  menu then offers Rename Many.
      Several_Selected     : Boolean := False;
      --  True when the selection is one file: an item's right-click menu
      --  then offers its checksum.
      One_File_Selected    : Boolean := False;
      --  True when a picture that can be turned is selected: an item's
      --  right-click menu then offers turning it.
      Pictures_Selected    : Boolean := False;
      --  True when the selection is two folders: an item's right-click menu
      --  then offers comparing them.
      Two_Folders_Selected : Boolean := False;
      --  Several items are selected, and all of them are PDFs.
      PDFs_Selected        : Boolean := False;
      --  Whether the selection is one PDF: its menu offers taking pages of it.
      PDF_Selected         : Boolean := False;
      --  True when the selection is one music file: an item's right-click
      --  menu then offers changing its details.
      Sound_Selected       : Boolean := False;
      --  Open as Administrator can work here (Files.Model.Can_Elevate).
      Can_Elevate          : Boolean := False;
      --  What the desktop can take of the selection (Files.Model.Handover.Offers).
      Handover             : Files.UI_Types.Handover_Offers;
      --  The window shows two panes (Files.Model.Tabs.Is_Split).
      Split_View           : Boolean := False;
      --  The window's tabs' names, and which is shown: none with one tab,
      --  when no tab bar is drawn.
      Tab_Names            : Files.Types.String_Vectors.Vector;
      Tab_Paths            : Files.Types.String_Vectors.Vector;
      First_Tab            : Positive := 1;
      Active_Tab           : Natural := 0;
      --  The shown tab being dragged: where it would go, or that it would
      --  go into a window of its own (Files.Model.Tab_Drag_Target).
      Tab_Drag_Target      : Natural := 0;
      Tab_Drag_Window      : Boolean := False;
      --  The tab dragged is another window's, coming in at Tab_Drag_Target.
      Tab_Drag_Joins       : Boolean := False;
      View_Mode            : Files.Preference_Types.View_Mode := Files.Preference_Types.Small_Icons;
      --  The view's icon size in percent of its own (Ctrl + wheel).
      Icon_Zoom            : Positive := 100;
      --  Folders open in place in this list (Files.Model.Expansion.Allowed):
      --  each row leaves room for a folder's arrow, a level's more for each
      --  level deeper.
      Folders_Open_In_Place : Boolean := False;
      Show_Extensions      : Boolean := True;
      Sort_Field           : Files.Types.Sort_Field := Files.Types.Sort_Name;
      Sort_Ascending       : Boolean := True;
      Sort_Menu_Open       : Boolean := False;
      Sort_Menu_Highlight  : Natural := 0;
      Item_Count           : Natural := 0;
      Visible_Count        : Natural := 0;
      Hidden_Count         : Natural := 0;
      Selected_Count        : Natural := 0;
      --  One selected row owns keyboard focus even when selection contains
      --  several rows. This is the one-based visible index, or zero.
      Primary_Selected_Visible_Index : Natural := 0;
      --  The keyboard cursor's visible index while it stands apart from the
      --  selection (Files.Model.Selection.Cursor_Is_Detached), else zero.
      Cursor_Visible_Index : Natural := 0;
      Free_Space_Known      : Boolean := False;
      Free_Space_Bytes      : Long_Long_Integer := 0;
      Total_Space_Bytes     : Long_Long_Integer := 0;
      --  When set, the status bar shows used space (Total - Free) rather than
      --  free space; toggled by clicking the field.
      Show_Used_Space       : Boolean := False;
      --  When set, the free-space field shows a graphical used/free bar instead
      --  of text; takes precedence over Show_Used_Space.
      Show_Space_Bar        : Boolean := False;
      --  When set, the field shows the size of everything listed
      --  (Listing_Total_Bytes; Listing_Total_Pending while a folder is still
      --  counted) and each folder row carries its full size (Total_State);
      --  takes precedence over both flags above. Off in the large icons
      --  view, which shows no sizes.
      Show_Item_Totals      : Boolean := False;
      --  Each row also shows its share of Listing_Total_Bytes
      --  (Model.Listing_Totals.Show_Space).
      Space_Shown           : Boolean := False;
      Listing_Total_Bytes   : Long_Long_Integer := 0;
      Listing_Total_Pending : Boolean := False;
      Filter_Text           : UString;
      --  Active filter-bar search scope and whether the current view holds
      --  recursive search results (name or content) rather than a plain
      --  directory listing, so the renderer can mark the results as a search rather than a directory.
      Search_Scope          : Files.UI_Types.Search_Scope := Files.UI_Types.Filter_Here;
      Search_Results_Active : Boolean := False;
      --  The search for the results shown goes on.
      Searching             : Boolean := False;
      --  Something is chosen in the search bar, open or not.
      Search_Is_Narrowed    : Boolean := False;
      --  The search bar under the toolbar: whether it is shown, what is
      --  chosen in it, the control that has the keyboard, and its open menu.
      Search_Bar_Open       : Boolean := False;
      Search_Choices        : Files.Filter_Terms.Choices;
      Search_Has_Keyboard   : Boolean := False;
      Search_Focused        : Files.Search_Bar.Control := Files.Search_Bar.Control'First;
      Search_Menu_Open      : Boolean := False;
      Search_Menu           : Files.Search_Bar.Menu := Files.Search_Bar.Menu'First;
      Search_Menu_Highlight : Positive := 1;
      --  Something is typed in the filter field and nothing answers it: no
      --  item here, or, where it searches further, a finished search for it.
      Filter_Finds_Nothing  : Boolean := False;
      Last_Error_Key        : UString;
      --  The last error's message, in the user's language, with the path
      --  it names (error.rename.stranded) filled in.
      Last_Error_Text       : UString;
      --  "Opening {name} ..." while a launch is being said
      --  (Files.Model.Note_Launch), else empty.
      Launch_Text           : UString;
      Focus                 : Files.UI_Types.Focus_Target := Files.UI_Types.Focus_None;
      Text_Cursor_Position  : Natural := 0;
      --  What is selected in that field, as byte offsets: from the first to
      --  just before the second, the same when nothing is.
      Text_Selected_From    : Natural := 0;
      Text_Selected_To      : Natural := 0;
      Path_Input_Text       : UString;
      Path_Input_Valid      : Boolean := True;
      Path_Input_Error_Key  : UString;
      Rename_Active         : Boolean := False;
      Temporary_Item_Active : Boolean := False;
      Temporary_Item_Name   : UString;
      Info_Pane_Open        : Boolean := False;
      --  True when the single selected item's permission bits can be edited in
      --  place through the info-pane rwx grid: exactly one non-trash item is
      --  selected, its mode was read, and the platform supports chmod.
      Permissions_Editable  : Boolean := False;
      --  True when the single selected item's ownership can be edited in the
      --  info pane: exactly one non-trash item is selected, its ownership was
      --  read, and the platform supports chown.
      Ownership_Editable    : Boolean := False;
      Settings_Pane_Open    : Boolean := False;
      Regexp_Helper_Open    : Boolean := False;
      --  True in the settings' own window: the pane takes all of it.
      Settings_Window       : Boolean := False;
      --  True in a preview's own window: the Quick Look panel takes all of it.
      Preview_Window        : Boolean := False;
      Icon_Theme            : Files.Icon_Themes.Icon_Theme := Files.Icon_Themes.Basic;
      Theme_Palette         : Guikit.Draw.Theme_Kind := Guikit.Draw.Theme_Dark;
      --  The colours of the text Quick Look shows.
      Syntax_Theme          : Guikit.Draw.Syntax_Theme := Guikit.Draw.Application_Colors;
      Info_Pane_Scroll_Lines : Natural := 0;
      Main_View_Scroll_Lines : Natural := 0;
      Root_Selector_Open    : Boolean := False;
      Root_Selected_Index   : Natural := 0;
      Roots                          : Root_Row_Vectors.Vector;
      Tree_Panel_Open       : Boolean := False;
      Tree_Panel_Scroll_Rows : Natural := 0;
      Tree_Rows             : Files.Folder_Tree.Visible_Row_Vectors.Vector;
      --  The tree structure revision Tree_Rows were taken at
      --  (Files.Model.Tree_Panel.Rows_Revision); 0 for none. A build keeps
      --  the rows while it stands instead of copying them again.
      Tree_Rows_Revision    : Natural := 0;
      --  Copy to.../Move to... destination picker state driving the tree: when
      --  active the panel shows a Choose/Cancel bar, the title names the copy or
      --  move intent, and the row whose path equals Tree_Panel.Pick_Target is marked.
      Tree_Pick_Active      : Boolean := False;
      Tree_Pick_Moving      : Boolean := False;
      Tree_Pick_Target      : UString;
      --  The side panel has the keyboard: the row whose path equals
      --  Tree_Panel.Cursor is marked instead of the current folder.
      Tree_Keyboard_Active  : Boolean := False;
      Tree_Cursor           : UString;
      Breadcrumb_Segments   : Files.Breadcrumbs.Segment_Vectors.Vector;
      Command_Palette_Open           : Boolean := False;
      Command_Enabled                : Command_Enablement_Array := [others => False];
      Items                          : Item_Snapshot_Vectors.Vector;
      --  With group headers among the rows, the row each visible index is
      --  drawn at (Layouts.Row_Position_Of), so a reveal or a drag preview
      --  does not search the rows for it; empty without headers, where the
      --  row is the visible index. Part of the rows: kept and copied with
      --  Items.
      Visible_Rows                   : Row_Index_Vectors.Vector;
      --  The rows that show a rename field, by the field's item index (the
      --  visible index of each). Part of the rows, like Visible_Rows.
      Renamed_Rows                   : Renamed_Row_Maps.Map;
      Selected_Info                  : Info_Snapshot_Vectors.Vector;
      --  A multi-item selection's info, field by field, formatted once per
      --  build rather than twice per frame (Info_Sections_Built: present).
      Info_Sections                  : Coalesced_Section_Vectors.Vector;
      Info_Sections_Built            : Boolean := False;
      --  Combined size of the whole selection (selected files plus the recursive
      --  size of selected folders). Selection_Total_Pending is True while any
      --  selected folder is still being measured, so the total is not yet final.
      Selection_Total_Bytes          : Long_Long_Integer := 0;
      Selection_Total_Pending        : Boolean := False;
      --  What a build that keeps the rows may keep with them: the model's
      --  selection revision the rows' Selected flags show, and the selection
      --  and folder-size revisions the total above was summed at. A header
      --  change (a folder size streaming in, a palette keystroke) then walks
      --  neither the rows nor the selection again. Natural'Last: not known.
      Rows_Selection_Revision        : Natural := Natural'Last;
      --  The model's rename revision the rows' rename text and carets show:
      --  a build that keeps the rows patches the renamed ones when it moved.
      Rows_Rename_Revision           : Natural := Natural'Last;
      Total_Selection_Revision       : Natural := Natural'Last;
      --  The listing totals' revision the rows' Total_State shows, and
      --  whether they were shown then: a build that keeps the rows reads
      --  the totals again when either moved.
      Rows_Totals_Revision           : Natural := Natural'Last;
      Rows_Totals_Shown              : Boolean := False;
      --  The media details' revision the rows' Media shows.
      Rows_Media_Revision            : Natural := Natural'Last;
      Total_Sizes_Revision           : Natural := Natural'Last;
      --  What the info-pane rows above were built from (Info_Pane_Key).
      Info_Key                       : Info_Pane_Key;
      Context_Menu_Open              : Boolean := False;
      Context_Menu_Highlight         : Natural := 0;
      --  The user's own commands, by the names the item menu shows.
      Own_Commands                   : Files.Types.String_Vectors.Vector;
      Context_Menu_X                 : Natural := 0;
      Context_Menu_Y                 : Natural := 0;
      Context_Menu_Target            : Files.UI_Types.Context_Menu_Target :=
        Files.UI_Types.Context_Menu_None;
      --  Detail-view column customization mirrored from settings so the pure
      --  layout functions can lay out only the visible columns, honour custom
      --  widths, and insert grouping bands without reaching back into settings.
      Detail_Columns_Visible         : Files.Preference_Types.Detail_Column_Visibility :=
        Files.Preference_Types.Default_Detail_Column_Visibility;
      Detail_Column_Widths           : Files.Preference_Types.Detail_Column_Widths :=
        Files.Preference_Types.Default_Detail_Column_Widths;
      Detail_Column_Order            : Files.Preference_Types.Detail_Column_Order :=
        Files.Preference_Types.Default_Detail_Column_Order;
      Group_By                       : Files.Preference_Types.Group_Mode := Files.Preference_Types.No_Grouping;
      --  Pending paste-conflict dialog: open when a paste/move is paused waiting
      --  for the user to resolve the colliding destination named Paste_Conflict_Name.
      Paste_Conflict_Open            : Boolean := False;
      Paste_Conflict_Name           : UString;
      Paste_Conflict_Apply_All      : Boolean := False;
      Paste_Progress                 : Paste_Progress_Snapshot;
      Quick_Look                     : Quick_Look_Snapshot;
      --  The print dialog over it.
      Print_Dialog                   : Files.Print_Types.Print_Dialog;
      --  Color-label swatch picker overlay: open when the user is choosing a
      --  label for the current selection.
      Label_Picker_Open              : Boolean := False;
      Label_Picker_Highlight         : Positive := Files.UI_Types.Clear_Swatch;
   end record;

   --  Window layout geometry. Re-exported from Guikit.Draw so backends can
   --  consume it without depending on this package; existing
   --  Files.Rendering.Layout_Metrics references keep compiling unchanged.
   subtype Layout_Metrics is Guikit.Draw.Layout_Metrics;

   --  Deterministic set of one-based visible item indices. Used to carry the
   --  items a marquee (rubber-band) rectangle touches from the pure hit-test to
   --  the selection reducer.
   package Visible_Index_Vectors renames Guikit.Item_Grid.Visible_Index_Vectors;

   --  Clickable controls of the paste dialogs, recorded by the frame as it
   --  draws them: the conflict dialog's buttons, its apply-to-all toggle and
   --  its close button, and the progress panel's Cancel.
   type Dialog_Hit_Kind is
     (Dialog_Hit_None,
      Dialog_Hit_Replace,
      Dialog_Hit_Skip,
      Dialog_Hit_Rename,
      Dialog_Hit_Cancel,
      Dialog_Hit_Apply_All,
      Dialog_Hit_Conflict_Close,
      Dialog_Hit_Progress_Cancel,
      Dialog_Hit_Progress_Pause);

   type Dialog_Hit_Region is record
      Kind   : Dialog_Hit_Kind := Dialog_Hit_None;
      X      : Natural := 0;
      Y      : Natural := 0;
      Width  : Natural := 0;
      Height : Natural := 0;
   end record;

   package Dialog_Hit_Region_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Dialog_Hit_Region);

   --  A clickable info-pane permission cell. Bit is the 0 .. 8 grid cell index
   --  in row-major order (rows user/group/other, columns read/write/execute),
   --  so the corresponding POSIX mode bit is 2 ** (8 - Bit).
   type Permission_Hit_Region is record
      Present : Boolean := False;
      Bit     : Natural := 0;
      X       : Natural := 0;
      Y       : Natural := 0;
      Width   : Natural := 0;
      Height  : Natural := 0;
   end record;

   package Permission_Hit_Region_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Permission_Hit_Region);

   --  A clickable info-pane ownership value. Is_Group is True for the group
   --  row and False for the owner row; clicking opens the ownership editor.
   type Ownership_Hit_Region is record
      Present  : Boolean := False;
      Is_Group : Boolean := False;
      X        : Natural := 0;
      Y        : Natural := 0;
      Width    : Natural := 0;
      Height   : Natural := 0;
   end record;

   package Ownership_Hit_Region_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Ownership_Hit_Region);

   --  A clickable part of the frame.
   type Click_Region is record
      X      : Natural := 0;
      Y      : Natural := 0;
      Width  : Natural := 0;
      Height : Natural := 0;
   end record;

   --  What a slider's track runs between, in percent, and what a place on
   --  it is rounded to.
   type Zoom_Limits is record
      Least : Positive := 1;
      Most  : Positive := 1;
      Step  : Positive := 1;
   end record;

   --  A frame's zoom slider: what it stands at, in percent, and what it runs
   --  between. Zoom 0 is no slider.
   type Shown_Slider is record
      Zoom   : Natural := 0;
      Limits : Zoom_Limits;
   end record;

   type Frame_Commands is record
      Layout        : Layout_Metrics;
      Theme_Palette : Guikit.Draw.Theme_Kind := Guikit.Draw.Theme_Dark;
      --  What the window puts in use before it draws the frame.
      Syntax_Theme  : Guikit.Draw.Syntax_Theme := Guikit.Draw.Application_Colors;
      --  The size of the text marked Zoomed, in percent of the window's.
      Text_Zoom     : Positive := 100;
      Rectangles    : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Triangles     : Guikit.Draw.Triangle_Command_Vectors.Vector;
      Text          : Guikit.Draw.Text_Command_Vectors.Vector;
      Icons         : Guikit.Draw.Icon_Command_Vectors.Vector;
      Overlay_Rectangles : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Overlay_Text       : Guikit.Draw.Text_Command_Vectors.Vector;
      --  Where each stacking level of the overlay ends, a level drawn whole
      --  before the next: a menu, a dialog or a tooltip covers the text and
      --  pictures of what it is opened over. Glyphs counts Overlay_Text.
      Overlay_Levels     : Guikit.Draw.Overlay_Level_Vectors.Vector;
      Tooltips      : Guikit.Draw.Tooltip_Command_Vectors.Vector;
      Accessibility : Guikit.Draw.Accessibility_Node_Vectors.Vector;
      --  The value of the slider among the nodes (Role_Slider).
      Slider        : Shown_Slider;
      --  Where the window draws the picture of the film previewed, above the
      --  rectangles and below all else; without a size there is none.
      Film          : Guikit.Draw.Image_Rectangle;
      Permission_Hits : Permission_Hit_Region_Vectors.Vector;
      Ownership_Hits : Ownership_Hit_Region_Vectors.Vector;
      --  The info pane's place of a photo, which a click shows on a map;
      --  without a size there is none.
      Place_Hit      : Click_Region;
      Dialog_Hits : Dialog_Hit_Region_Vectors.Vector;
   end record;

   --  The rectangle that dims the whole window under a modal panel: what the
   --  frame builder and the window layer both lay under one.
   --
   --  @param Width Window width in pixels.
   --  @param Height Window height in pixels.
   --  @return The backdrop, in the modal backdrop colour.
   function Modal_Backdrop (Width, Height : Natural) return Guikit.Draw.Rectangle_Command is
     ((X => 0, Y => 0, Width => Width, Height => Height, Color => Guikit.Draw.Modal_Backdrop_Color));

   --  Where the open overlay on top in Snapshot stands in
   --  Files.UI_Types.Overlay_Stack: the first open one, as
   --  Files.Model.Topmost_Overlay finds it in the model the snapshot was
   --  built from.
   --
   --  @param Snapshot Snapshot to inspect.
   --  @return Its index in Files.UI_Types.Overlay_Stack, or 0 when none is open.
   function Topmost_Overlay_Position (Snapshot : View_Snapshot) return Natural;

   --  How many selected items the info pane lists in detail
   --  (Files.UI_Types.Max_Info_Items).
   Max_Info_Items : constant := Files.UI_Types.Max_Info_Items;

   --  Build an immutable view snapshot with loaded settings summary data, as
   --  of the clock now.
   --
   --  @param Model Source window model.
   --  @param Settings Loaded settings model.
   --  @return Immutable snapshot safe for rendering.
   function Build_Snapshot
     (Model    : Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return View_Snapshot;

   --  Build_Snapshot into Snapshot in place, which spares a large folder's
   --  snapshot the two copies a function result costs.
   --
   --  @param Snapshot Rebuilt; with Keep_Rows its rows are kept.
   --  @param Model Source window model.
   --  @param Settings Settings model.
   --  @param Now The wall-clock time it shows the folder at; it keeps the
   --    start of that minute (Files.Timing.Minute_Start).
   --  @param Keep_Rows Snapshot's rows are still right but for which are
   --    selected (Files.Model.Rows_Revision has not moved since they were
   --    built): only their selected flags are set.
   --  @param Path_References_Changed With Keep_Rows, the favorites or labels
   --    moved since the rows were built: each row's star and label are read
   --    again (a lookup per row, not a rebuild).
   procedure Build_Snapshot_Into
     (Snapshot                : in out View_Snapshot;
      Model                   : Files.Model.Window_Model;
      Settings                : Files.Settings.Settings_Model;
      Now                     : Ada.Calendar.Time;
      Keep_Rows               : Boolean := False;
      Path_References_Changed : Boolean := False);

   --  Give Target Source's rows and what is kept with them (the row of each
   --  visible index, the renamed rows, the selection their flags show, the
   --  selection total and what it was summed at, the info pane's rows and
   --  what they were built from), for a Build_Snapshot_Into that keeps the
   --  rows into another snapshot than the one they were built in. The one
   --  list of what a build keeps: Build_Snapshot_Into carries its own kept
   --  fields across its reset with Move => True, so a field kept in one
   --  place and not the other cannot happen.
   --
   --  @param Target Snapshot to build into next, with Keep_Rows.
   --  @param Source Snapshot whose rows are still right; left as it was
   --    unless Move, which takes its containers instead of copying them.
   --  @param Move Take Source's containers (cheap) rather than copy them.
   procedure Copy_Rows (Target, Source : in out View_Snapshot; Move : Boolean := False);

   --  The model's visible index of the item drawn at Index in Drawn, a
   --  snapshot that may be older than the model's listing (a watched change,
   --  a key that navigated): the drawn item found again by its path. A name
   --  repeats across folders and in search results, so it is not enough.
   --
   --  @param Drawn The snapshot the frame on screen was built from.
   --  @param Index A visible index in Drawn (0 for none).
   --  @param Model The window's model now.
   --  @return The item's visible index in Model, or 0 when it is gone.
   function Item_Now
     (Drawn : View_Snapshot;
      Index : Natural;
      Model : Files.Model.Window_Model)
      return Natural;

   --  Where the pointer is and what it is doing, as a frame draws it: the
   --  hover highlight and tooltips, the pressed control, a dragged item's
   --  preview -- all at the one pointer position -- and the marquee
   --  rectangle. In framebuffer pixels; Has_Hover says whether the position
   --  means anything, Marquee_Active whether the rectangle does. A control
   --  is drawn pressed only while the pointer is on it and the press began on
   --  it (Press_X, Press_Y): a drag that crosses buttons presses none.
   type Pointer_State is record
      Hover_X         : Natural := 0;
      Hover_Y         : Natural := 0;
      Has_Hover       : Boolean := False;
      --  A button is held down at the pointer, pressed where Press_X/Y say.
      Pressed         : Boolean := False;
      Press_X         : Natural := 0;
      Press_Y         : Natural := 0;
      --  An item is being dragged with the pointer: its visible index.
      Dragging        : Boolean := False;
      Drag_Item_Index : Natural := 0;
      Marquee_Active  : Boolean := False;
      Marquee_X       : Natural := 0;
      Marquee_Y       : Natural := 0;
      Marquee_W       : Natural := 0;
      Marquee_H       : Natural := 0;
      --  The pointer has rested long enough for the hover tooltip: False
      --  while it moves, so a tooltip shows only after a short pause.
      Tooltip_Ready   : Boolean := True;
      --  A details-header column is being dragged to a new place (past the
      --  drag threshold): which one. The header tints it and marks where it
      --  would land at Hover_X.
      Reordering      : Boolean := False;
      Reorder_Column  : Files.Preference_Types.Optional_Detail_Column :=
        Files.Preference_Types.Optional_Detail_Column'First;
   end record;

   --  No pointer in the window.
   No_Pointer : constant Pointer_State := (others => <>);

   --  Build a backend-neutral render command list from an immutable snapshot.
   --
   --  The returned commands describe visible filled rectangles and text runs.
   --  Rendering backends consume the commands; this function does not access
   --  the filesystem, mutate model state, or execute commands.
   --
   --  @param Snapshot View snapshot to render.
   --  @param Width Window width in pixels.
   --  @param Height Window height in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @param Pointer Where the pointer is and what it is doing.
   --  @return Frame command list for a renderer backend.
   function Build_Frame_Commands
     (Snapshot    : View_Snapshot;
      Width       : Natural;
      Height      : Natural;
      Line_Height : Positive;
      Pointer     : Pointer_State := No_Pointer)
      return Frame_Commands;

   --  The Details rows' cell texts and accessibility descriptions a window
   --  has formatted, kept across the frames drawn from one snapshot build: a
   --  pointer move rebuilds the frame but not the snapshot, so the rows it
   --  draws again need not be humanized and localized again. Only drawn rows
   --  are formatted, and only once a build: the rows a snapshot keeps across
   --  a new minute (relative times) or a column drag (descriptions) belong
   --  to a new build, so they are never baked into the snapshot itself.
   type Row_Text_Cache is private;

   --  Build_Frame_Commands with the window's row texts: those formatted for
   --  the same build are read back, the rest formatted and kept.
   --
   --  @param Snapshot View snapshot to render.
   --  @param Build Which build Snapshot is (Files.Application.Snapshot_Slots.Slot_Contents):
   --    equal numbers mean equal contents but for the scroll offsets, which
   --    the row texts do not depend on.
   --  @param Row_Texts The window's cache; cleared when Build moves.
   --  @param Width Window width in pixels.
   --  @param Height Window height in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @param Pointer Where the pointer is and what it is doing.
   --  @return Frame command list for a renderer backend.
   function Build_Frame_Commands
     (Snapshot    : View_Snapshot;
      Build       : Natural;
      Row_Texts   : in out Row_Text_Cache;
      Width       : Natural;
      Height      : Natural;
      Line_Height : Positive;
      Pointer     : Pointer_State := No_Pointer)
      return Frame_Commands;

   --  The font pixel size whose Cell_Height_For a line height is.
   --
   --  @param Line_Height Text line height in pixels.
   --  @return The font pixel size.
   function Font_Size_For (Line_Height : Positive) return Positive is
     (Positive'Max (1, Guikit.Layout.Saturating_Add (Guikit.Layout.Saturating_Multiply (Line_Height, 4), 4) / 5));

   --  The text line height for a font pixel size.
   --
   --  @param Size Font pixel size.
   --  @return Line height, the text cell height, in pixels.
   function Cell_Height_For (Size : Positive) return Positive is
     (Positive'Max (1, Size * 5 / 4));

   --  A font pixel size at a zoom.
   --
   --  @param Size Font pixel size.
   --  @param Zoom The zoom in percent.
   --  @return The zoomed font pixel size.
   function Zoomed_Font_Size (Size : Positive; Zoom : Positive) return Positive is
     (Positive'Max (1, Guikit.Layout.Saturating_Multiply (Size, Zoom) / 100));

   --  The line height of the main view's items, whose names and details its
   --  zoom sizes with their icons: in the small icons and the details view
   --  the text goes with the icon, under large icons it is never smaller
   --  than the window's own.
   --
   --  @param Line_Height The window's text line height in pixels.
   --  @param View The view shown.
   --  @param Zoom Its zoom in percent (Icon_Zoom).
   --  @return The items' text line height in pixels.
   function Item_Line_Height
     (Line_Height : Positive;
      View        : Files.Preference_Types.View_Mode;
      Zoom        : Positive)
      return Positive;

   --  The line height of a preview's text, which its zoom sizes apart from
   --  the window's own text.
   --
   --  @param Look The preview shown.
   --  @param Line_Height The window's text line height in pixels.
   --  @return The preview's text line height in pixels.
   function Preview_Line_Height (Look : Quick_Look_Snapshot; Line_Height : Positive) return Positive is
     (if Look.Text_Zoom = 100 then Line_Height
      else Cell_Height_For (Zoomed_Font_Size (Font_Size_For (Line_Height), Look.Text_Zoom)));

private

   --  The size of the items' text in percent of the window's.
   --
   --  @param View The view shown.
   --  @param Zoom Its zoom in percent.
   --  @return Zoom, under large icons at least 100.
   function Item_Text_Zoom (View : Files.Preference_Types.View_Mode; Zoom : Positive) return Positive is
     (case View is
         when Files.Preference_Types.Large_Icons => Positive'Max (100, Zoom),
         when Files.Preference_Types.Small_Icons | Files.Preference_Types.Details => Zoom);

   --  What is left of a view's zoom for its icons once the items' line
   --  height has taken its part: large icons below 100 percent alone.
   --
   --  @param View The view shown.
   --  @param Zoom Its zoom in percent.
   --  @return The icons' zoom at Item_Line_Height.
   function Item_Icon_Zoom (View : Files.Preference_Types.View_Mode; Zoom : Positive) return Positive is
     (case View is
         when Files.Preference_Types.Large_Icons => Positive'Min (100, Zoom),
         when Files.Preference_Types.Small_Icons | Files.Preference_Types.Details => 100);

   function Item_Line_Height
     (Line_Height : Positive;
      View        : Files.Preference_Types.View_Mode;
      Zoom        : Positive)
      return Positive is
     (if Item_Text_Zoom (View, Zoom) = 100 then Line_Height
      else Cell_Height_For (Zoomed_Font_Size (Font_Size_For (Line_Height), Item_Text_Zoom (View, Zoom))));

   --  Whether Snapshot shows Overlay open: the snapshot's own flag for each
   --  Files.UI_Types.Input_Overlay.
   --
   --  @param Snapshot Snapshot to inspect.
   --  @param Overlay The overlay asked about.
   --  @return True when the snapshot has Overlay open.
   function Overlay_Open
     (Snapshot : View_Snapshot;
      Overlay  : Files.UI_Types.Input_Overlay)
      return Boolean is
     (case Overlay is
         when Files.UI_Types.Settings_Pane_Overlay   => Snapshot.Settings_Pane_Open,
         when Files.UI_Types.Regexp_Helper_Overlay   => Snapshot.Regexp_Helper_Open,
         when Files.UI_Types.Command_Palette_Overlay => Snapshot.Command_Palette_Open,
         when Files.UI_Types.Root_Selector_Overlay   => Snapshot.Root_Selector_Open,
         when Files.UI_Types.Sort_Menu_Overlay       => Snapshot.Sort_Menu_Open,
         when Files.UI_Types.Search_Menu_Overlay     => Snapshot.Search_Menu_Open,
         when Files.UI_Types.Context_Menu_Overlay    => Snapshot.Context_Menu_Open,
         when Files.UI_Types.Label_Picker_Overlay    => Snapshot.Label_Picker_Open,
         when Files.UI_Types.Quick_Look_Overlay      => Snapshot.Quick_Look.Open,
         when Files.UI_Types.Print_Dialog_Overlay    => Snapshot.Print_Dialog.Open,
         when Files.UI_Types.Tree_Pick_Overlay       => Snapshot.Tree_Pick_Active,
         when Files.UI_Types.Paste_Conflict_Overlay  => Snapshot.Paste_Conflict_Open,
         when Files.UI_Types.Foreground_Job_Overlay  => Snapshot.Paste_Progress.Open);

   --  One text per details column: the column names a row's accessibility
   --  description repeats, or one row's cells.
   type Detail_Column_Texts is array (Files.Preference_Types.Detail_Column) of UString;

   --  One drawn row's texts.
   type Row_Texts_Entry is record
      Cells       : Detail_Column_Texts;
      Description : UString;
   end record;

   function Hash_Row (Index : Positive) return Ada.Containers.Hash_Type is
     (Ada.Containers.Hash_Type'Mod (Index));

   --  By the row's index in the snapshot's items: a handful of drawn rows,
   --  so clearing it when the build moves costs nothing in a large folder.
   package Row_Text_Maps is new Ada.Containers.Hashed_Maps
     (Key_Type        => Positive,
      Element_Type    => Row_Texts_Entry,
      Hash            => Hash_Row,
      Equivalent_Keys => "=");

   type Row_Text_Cache is record
      --  The build the rows were formatted for; 0 never matches a build.
      Build : Natural := 0;
      Rows  : Row_Text_Maps.Map;
   end record;

   --  The text cell width is the advance every layout measures labels with,
   --  taken from the same line height. Derived separately (Size * 3 / 4) it
   --  came out a pixel wider at some sizes, so labels sized to fit lost their
   --  last character and large fonts read "Klei", "Gro", "hom".
   --
   --  @param Size Font pixel size.
   --  @return Text cell width in pixels.
   function Cell_Width_For (Size : Positive) return Positive is
     (Guikit.Layout.Caret_Advance_Width (Cell_Height_For (Size)));

   --  The index of the first overlay of Files.UI_Types.Overlay_Stack open in
   --  Snapshot, looking from From down.
   --
   --  @param Snapshot Snapshot to inspect.
   --  @param From Index in Files.UI_Types.Overlay_Stack to start at.
   --  @return The index found, or 0 when none from From is open.
   function First_Open_Overlay (Snapshot : View_Snapshot; From : Positive) return Natural is
     (if From > Files.UI_Types.Overlay_Stack'Last then 0
      elsif Overlay_Open (Snapshot, Files.UI_Types.Overlay_Stack (From)) then From
      else First_Open_Overlay (Snapshot, From + 1));

   function Topmost_Overlay_Position (Snapshot : View_Snapshot) return Natural is
     (First_Open_Overlay (Snapshot, Files.UI_Types.Overlay_Stack'First));

end Files.Rendering;
