with Files.Preference_Types;
with Ada.Containers.Vectors;

with Files.Commands;
with Files.Types;
with Guikit.Item_Grid;
with Guikit.Layout;
with Guikit.Segmented;
with Guikit.Text_Fields;

--  Where everything a frame draws lies: the window's regions, the items, the
--  panels and overlays, the rows of lists and menus -- worked out from a view
--  snapshot and the window's size, by the frame builder, the hit tests
--  (Files.Rendering.Hit), the input translation (Files.Events) and the
--  window layer alike, so what is drawn and what is hit agree.
package Files.Rendering.Layouts is

   --  Pieces every region shares: the panel close button, the paddings, the
   --  font box, the default window size.

   --  A panel's top-right close (X) button: Guikit's, which every panel --
   --  files' and guikit's own -- draws and hit-tests by.
   subtype Close_Button_Layout is Guikit.Layout.Close_Button_Layout;

   --  Calculate the top-right close (X) button rectangle for an overlay panel
   --  (Guikit.Layout.Panel_Close_Button): Visible is False when the panel is
   --  too small to host the button, which is then neither drawn nor hit.
   --
   --  @param Panel_X Panel left edge in pixels.
   --  @param Panel_Y Panel top edge in pixels.
   --  @param Panel_Width Panel width in pixels.
   --  @param Panel_Height Panel height in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @return Close-button rectangle; Visible is False when it does not fit.
   function Panel_Close_Button
     (Panel_X      : Natural;
      Panel_Y      : Natural;
      Panel_Width  : Natural;
      Panel_Height : Natural;
      Line_Height  : Positive)
      return Close_Button_Layout renames Guikit.Layout.Panel_Close_Button;

   --  An input field's inner padding at a line height: Guikit's, scaled with
   --  the text past Guikit.Layout.Reference_Line_Height.
   --
   --  @param Line_Height The line height in use.
   --  @return The padding in pixels.
   function Field_Padding (Line_Height : Positive) return Natural renames Guikit.Layout.Field_Padding;

   --  The inset of the bottom bar's status fields (the counts and the free
   --  space) from their edges, which the splitter and the renderer share:
   --  8 px at Guikit.Layout.Reference_Line_Height, scaled with the text.
   --
   --  @param Line_Height The line height in use.
   --  @return The inset in pixels.
   function Status_Field_Padding (Line_Height : Positive) return Natural is
     (Guikit.Layout.Scaled (8, Line_Height));

   --  Height of the font box a line of text is drawn in: four fifths of the
   --  line height, the size guikit renders glyphs at.
   --
   --  @param Line_Height Text line height in pixels.
   --  @return Font box height in pixels.
   function Font_Box_Height (Line_Height : Positive) return Natural
   is (Guikit.Layout.Saturating_Multiply (Line_Height, 4) / 5);

   --  A window's size when the settings name none, and the size the smoke
   --  runs render at.
   Default_Window_Width  : constant := 1024;

   Default_Window_Height : constant := 768;

   --  The main view: its items' cells, its scroll and reveal, the marquee,
   --  the rename field, and the details columns' geometry.

   --  Per-item geometry is Guikit.Item_Grid's; the layout code here and its
   --  clients name it by these short names.
   subtype Item_Layout is Guikit.Item_Grid.Item_Layout;

   package Item_Layout_Vectors renames Guikit.Item_Grid.Item_Layout_Vectors;

   --  The item cells on screen only (Guikit.Item_Grid.Placed_Layout): what
   --  a frame draws and a pointer hits, without an entry per item.
   subtype Placed_Item_Layout is Guikit.Item_Grid.Placed_Layout;

   --  A placed layout's cell for a position: all-zero off screen.
   --
   --  @param Items Placed item cells.
   --  @param Position One-based row position.
   --  @return The position's cell.
   function Cell_At (Items : Placed_Item_Layout; Position : Positive) return Item_Layout
     renames Guikit.Item_Grid.Cell_At;

   --  The room a folder's arrow takes at the left of a Details row, where
   --  folders open in place, and the room each level deeper indents by.
   --
   --  @param Line_Height The text line height in pixels.
   --  @return The arrow's width in pixels.
   function Folder_Arrow_Width (Line_Height : Positive) return Positive is (Line_Height);

   type Main_View_Layout is record
      Columns           : Positive := 1;
      Content_Height    : Natural := 0;
      Scroll_Pixels     : Natural := 0;
      Scrollbar_Visible : Boolean := False;
      Scrollbar_X       : Natural := 0;
      Scrollbar_Y       : Natural := 0;
      Scrollbar_Thumb_Y : Natural := 0;
      Scrollbar_Width   : Natural := 0;
      Scrollbar_Height  : Natural := 0;
      Scrollbar_Track_Height : Natural := 0;
      --  Row geometry, so callers can tell which rows the viewport shows: an
      --  item at snapshot position P sits on row (P - 1) / Columns, Row_Stride
      --  pixels apart, each Cell_Height tall, in a Viewport_Height window that
      --  scrolls at most Max_Scroll_Pixels.
      Cell_Height       : Natural := 0;
      Row_Stride        : Natural := 0;
      Viewport_Height   : Natural := 0;
      --  How much of a row may be cut off with nothing of it lost: the room
      --  an icon view's cell keeps free under its text. Viewport_Height
      --  counts it in, so a row short of that alone is a whole one.
      Row_Spare         : Natural := 0;
      Max_Scroll_Pixels : Natural := 0;
   end record;

   --  The main content rectangle: the main-view region inset on all sides by the
   --  content padding, dropping the inset when the region is too small to hold
   --  it. Shared by the item layout, the details header/rows, and their click
   --  hit-tests so they agree on the drawable content area.
   type Content_Rectangle is record
      X      : Natural := 0;
      Y      : Natural := 0;
      Width  : Natural := 0;
      Height : Natural := 0;
   end record;

   --  The main content rectangle for a window layout.
   --
   --  @param Layout High-level window layout metrics.
   --  @return The main-view content rectangle: padded at the top and the
   --    sides, and reaching the bottom bar.
   function Main_Content_Rect (Layout : Layout_Metrics) return Content_Rectangle;

   --  Geometry of one detail-view column: whether it is shown and, when shown,
   --  its left edge and width in window pixels.
   type Detail_Column_Geometry is record
      Visible : Boolean := False;
      X       : Natural := 0;
      Width   : Natural := 0;
   end record;

   type Detail_Column_Geometry_Array is
     array (Files.Preference_Types.Detail_Column) of Detail_Column_Geometry;

   --  Calculate stable layout metrics for a window.
   --
   --  @param Snapshot View snapshot to lay out.
   --  @param Width Window width in pixels.
   --  @param Height Window height in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @return Layout metrics.
   function Calculate_Layout
     (Snapshot    : View_Snapshot;
      Width       : Natural;
      Height      : Natural;
      Line_Height : Positive)
      return Layout_Metrics;

   --  Calculate item rectangles for the active view mode.
   --
   --  @param Snapshot View snapshot to lay out.
   --  @param Layout High-level window layout metrics.
   --  @param Line_Height Text line height in pixels.
   --  @return Item layout rectangles in visible-item order: the cells on
   --    screen; items scrolled out of view have no area.
   function Calculate_Item_Layout
     (Snapshot    : View_Snapshot;
      Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Item_Layout_Vectors.Vector;

   --  The cells Calculate_Item_Layout gives an area, and only those: the
   --  layout a frame draws and a click or a marquee hits.
   --
   --  @param Snapshot Immutable view snapshot.
   --  @param Layout Window layout metrics.
   --  @param Line_Height Text line height in pixels.
   --  @param Whole_Content False for the cells on screen, where items
   --    scrolled out of view have no area; True for every item at its place
   --    in the unscrolled content (on-screen Y plus the scroll in pixels), as
   --    a marquee that scrolls the view needs.
   --  @param Window_Top With Whole_Content, where the items needed start, in
   --    the result's coordinates (the frame's, plus the scroll in pixels).
   --  @param Window_Height With Whole_Content, how far they reach: only cells
   --    overlapping that band are placed (the rest have no area), so a marquee
   --    over a large folder does not lay out every item; 0 places them all.
   --  @param Extra_Height Without Whole_Content, how much further down than
   --    the view cells are placed: a row's height gives the row after the
   --    last whole one its cells, for drawing it cut off at the view's end.
   --  @return The placed cells, in visible-item order.
   function Place_Item_Layout
     (Snapshot      : View_Snapshot;
      Layout        : Layout_Metrics;
      Line_Height   : Positive;
      Whole_Content : Boolean := False;
      Window_Top    : Natural := 0;
      Window_Height : Natural := 0;
      Extra_Height  : Natural := 0)
      return Placed_Item_Layout;

   --  The cells as they are seen, for whatever a pointer is over: the whole
   --  rows' (Place_Item_Layout), and those of the row cut off at the view's
   --  end as far down as it is drawn.
   --
   --  @param Snapshot Immutable view snapshot.
   --  @param Layout Window layout metrics.
   --  @param Line_Height Text line height in pixels.
   --  @return The placed cells, in visible-item order.
   function Shown_Item_Layout
     (Snapshot    : View_Snapshot;
      Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Placed_Item_Layout;

   --  Calculate main-view scroll metrics for the current view snapshot.
   --
   --  @param Snapshot Immutable view snapshot.
   --  @param Layout Window layout metrics.
   --  @param Line_Height Text line height in pixels.
   --  @return Main-view content and scrollbar layout.
   function Calculate_Main_View_Layout
     (Snapshot    : View_Snapshot;
      Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Main_View_Layout;

   --  Where the item with Visible_Index sits among the snapshot's rows (and
   --  so in Calculate_Item_Layout's result). Visible indices count items
   --  only, while the rows also hold group-header rows when grouping is on,
   --  so the two differ after the first header.
   --
   --  @param Snapshot View snapshot holding the rows.
   --  @param Visible_Index Visible index of the item, as Hit.Item_At answers.
   --  @return One-based row position, or 0 when no row has Visible_Index.
   function Row_Position_Of
     (Snapshot      : View_Snapshot;
      Visible_Index : Natural)
      return Natural;

   --  Where one wheel step of a main view whose rows are at least a line
   --  tall takes its scroll, in lines. The view draws its offset snapped down
   --  to whole row periods, and a row period (an icon cell plus its gap) is
   --  rarely a whole number of lines, so a step in lines alone can land
   --  inside the row already shown and move nothing. The step is therefore
   --  made in rows -- at least one, as many as the lines asked for cover --
   --  from the offset actually drawn, then expressed as the fewest lines
   --  whose snapped offset is that row (Lines_For_Offset); at the end the
   --  exact maximum takes over, as the drawing does.
   --
   --  @param Main Main-view layout (row period, drawn offset).
   --  @param Line_Height Text line height in pixels.
   --  @param Maximum The view's largest scroll, in lines.
   --  @param Lines The wheel step in lines, negative towards the top.
   --  @return The scroll position the step reaches, in lines.
   function Main_View_Wheel_Lines
     (Main        : Main_View_Layout;
      Line_Height : Positive;
      Maximum     : Natural;
      Lines       : Integer)
      return Natural;

   --  The main-view scroll, in lines, that shows the item with Visible_Index
   --  whole: unchanged when it already is, otherwise just far enough that it
   --  becomes the first or the last row in view.
   --
   --  @param Snapshot View snapshot holding the item and the current scroll.
   --  @param Layout High-level window layout metrics.
   --  @param Line_Height Text line height in pixels.
   --  @param Visible_Index Visible index of the item to show.
   --  @return Scroll position in lines.
   function Scroll_Lines_Revealing
     (Snapshot      : View_Snapshot;
      Layout        : Layout_Metrics;
      Line_Height   : Positive;
      Visible_Index : Positive)
      return Natural;

   --  How many whole item rows the main view shows at once (at least one).
   --
   --  @param Snapshot View snapshot to lay out.
   --  @param Layout High-level window layout metrics.
   --  @param Line_Height Text line height in pixels.
   --  @return Rows in view.
   function Main_View_Page_Rows
     (Snapshot    : View_Snapshot;
      Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Positive;

   --  Largest line offset the main view can take, as wheel, track-click,
   --  thumb-drag and marquee auto-scroll handling all bound it: its viewport
   --  is the scrollbar track.
   --
   --  @param Main Main-view layout.
   --  @param Line_Height Pixels scrolled per line.
   --  @return Maximum scroll offset in lines; zero when no scrollbar shows.
   function Main_View_Max_Scroll
     (Main        : Main_View_Layout;
      Line_Height : Positive)
      return Natural;

   --  A marquee band: where it is drawn on screen, and the content it covers
   --  -- the same band in unscrolled content coordinates, so a row the
   --  auto-scroll moved off screen is still inside it.
   type Marquee_Band is record
      Screen_X, Screen_Y, Screen_Width, Screen_Height     : Natural := 0;
      Content_X, Content_Y, Content_Width, Content_Height : Natural := 0;
   end record;

   --  The band between a marquee's origin and the cursor, both screen
   --  points (negative ones clamp to 0), over rows scrolled by Scroll_Pixels.
   --
   --  @param Origin_X Where the drag started, kept on its row (Follow_Marquee_Origin).
   --  @param Origin_Y Where the drag started, kept on its row.
   --  @param Cursor_X Where the cursor is.
   --  @param Cursor_Y Where the cursor is.
   --  @param Scroll_Pixels How far the rows are scrolled.
   --  @return The band on screen and over the content.
   function Marquee_Band_Of
     (Origin_X, Origin_Y, Cursor_X, Cursor_Y : Integer;
      Scroll_Pixels                          : Natural)
      return Marquee_Band;

   --  A marquee's origin kept on the row the press was on: shifted by how
   --  far the rows moved since it was placed (a wheel turn, an auto-scroll).
   --
   --  @param Origin_Y The origin's screen y when the rows were at Was_Pixels.
   --  @param Was_Pixels The scroll it was placed at.
   --  @param Now_Pixels The scroll now.
   --  @return The origin's screen y now.
   function Follow_Marquee_Origin (Origin_Y : Integer; Was_Pixels, Now_Pixels : Natural) return Integer is
     (Origin_Y - (Integer (Now_Pixels) - Integer (Was_Pixels)));

   --  The scroll an auto-scroll step lands on: Current moved by Step lines,
   --  kept within 0 .. Max_Lines.
   --
   --  @param Current The scroll now, in lines.
   --  @param Step The step, Marquee_Auto_Scroll_Step's.
   --  @param Max_Lines The furthest the view scrolls.
   --  @return The scroll to set.
   function Auto_Scrolled_Lines (Current : Natural; Step : Integer; Max_Lines : Natural) return Natural is
     (Natural (Integer'Max (0, Integer'Min (Integer (Current) + Step, Integer (Max_Lines)))));

   --  How many text lines to auto-scroll the item view during a marquee drag,
   --  given the pointer's y and the scrollable rows region. Negative scrolls up,
   --  positive scrolls down, zero holds. It engages within one Line_Height of the
   --  region's top or bottom edge (so the pointer need not leave the window to
   --  reach beyond the fold), and accelerates with distance past the edge up to
   --  Max_Step lines per call. Lets a rubber-band gesture reach items above or
   --  below the current view.
   --
   --  @param Cursor_Y Pointer y in framebuffer pixels.
   --  @param Region_Top Top of the scrollable rows region in framebuffer pixels.
   --  @param Region_Bottom Bottom of that region in framebuffer pixels.
   --  @param Line_Height Row height in pixels; also the edge-zone thickness.
   --  @param Max_Step Largest step magnitude in lines.
   --  @return Signed line delta (negative up, positive down, zero none).
   function Marquee_Auto_Scroll_Step
     (Cursor_Y      : Integer;
      Region_Top    : Integer;
      Region_Bottom : Integer;
      Line_Height   : Positive;
      Max_Step      : Positive := 4)
      return Integer;

   --  Return the horizontal extent of an item's inline rename field.
   --
   --  Both the renderer and the click hit-test use this so the editable region
   --  they present exactly matches the region a click resolves against.
   --
   --  @param Item Item cell layout.
   --  @param View_Mode Active view mode.
   --  @param Renaming Whether the item is currently being renamed.
   --  @param Field_X Left edge of the rename field.
   --  @param Field_W Width of the rename field.
   --  @param Line_Height Current line height.
   procedure Rename_Field_Extent
     (Item        : Item_Layout;
      View_Mode   : Files.Preference_Types.View_Mode;
      Renaming    : Boolean;
      Field_X     : out Natural;
      Field_W     : out Natural;
      Line_Height : Positive);

   --  The toolbar: its buttons, the path field (breadcrumbs and the favourite
   --  star), the filter field and the search bar's button, the view-mode
   --  segments, and the text fields' scrolling.

   --  Zero-based index of a left-toolbar button, left to right.
   subtype Toolbar_Button_Index is Natural range 0 .. Guikit.Layout.Toolbar_Button_Count - 1;

   --  The command each left-toolbar button triggers, by button index. The
   --  toolbar renderer and the toolbar click hit-test share this one table.
   Toolbar_Button_Commands : constant array (Toolbar_Button_Index) of Files.Commands.Registered_Command_Id :=
     [Files.Commands.Select_Drive_Command,
      Files.Commands.Toggle_Folder_Tree_Command,
      Files.Commands.Navigate_Home_Command,
      Files.Commands.Navigate_Back_Command,
      Files.Commands.Navigate_Forward_Command,
      Files.Commands.Navigate_Parent_Command,
      Files.Commands.Create_File_Command,
      Files.Commands.Delete_Selected_Items_Command];

   --  The first button of the file-action group (create/delete); the buttons
   --  before it form the navigation group. The renderer widens the padding on
   --  both sides of this boundary and draws a divider at its left edge.
   First_File_Action_Button : constant Toolbar_Button_Index := 6;

   --  Height of the toolbar at Line_Height, as the layout and every hit-test
   --  use it.
   --
   --  @param Line_Height Text line height in pixels.
   --  @return Toolbar height in pixels.
   function Toolbar_Height (Line_Height : Positive) return Natural;

   --  Where the toolbar starts: under the tab bar, so the path and the
   --  fields read as the shown tab's; at the top with one tab (no bar).
   --
   --  @param Snapshot View snapshot.
   --  @param Line_Height Text line height in pixels.
   --  @return The toolbar's top.
   function Toolbar_Y (Snapshot : View_Snapshot; Line_Height : Positive) return Natural;

   --  The main window's toolbar: guikit's, its right section the filter field
   --  and the search bar's button, and the path field with the rest.
   --
   --  @param Width Window width in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @return Its sections.
   function Main_Toolbar (Width : Natural; Line_Height : Positive) return Guikit.Layout.Toolbar_Layout;

   --  @param Toolbar The main window's toolbar (Main_Toolbar).
   --  @return Left edge of the search bar's button, Button_Width wide.
   function Search_Bar_Button_X (Toolbar : Guikit.Layout.Toolbar_Layout) return Natural;

   --  The top of the toolbar's buttons and fields, which share one box
   --  height (Guikit.Layout.Toolbar_Input_Height): drawing and every hit
   --  test place them by it.
   --
   --  @param Toolbar_Top The toolbar's top (Toolbar_Y).
   --  @param Line_Height Text line height in pixels.
   --  @return The boxes' top in window pixels.
   function Toolbar_Box_Y (Toolbar_Top : Natural; Line_Height : Positive) return Natural is
     (Guikit.Layout.Saturating_Add (Toolbar_Top, Guikit.Layout.Toolbar_Input_Y (Line_Height)));

   --  The tab bar's top: the window's. It reaches down to the toolbar, and
   --  is empty when the window has one tab.
   Tab_Bar_Y : constant Natural := 0;

   --  @param Snapshot View snapshot.
   --  @param Line_Height Text line height in pixels.
   --  @return The bar's height; 0 when there is no bar.
   function Tab_Bar_Rows_Height (Snapshot : View_Snapshot; Line_Height : Positive) return Natural renames Toolbar_Y;

   type Breadcrumb_Segment_Layout is record
      Segment_Index : Natural := 0;
      X             : Natural := 0;
      Y             : Natural := 0;
      Width         : Natural := 0;
      Height        : Natural := 0;
      Clickable     : Boolean := True;
   end record;

   package Breadcrumb_Segment_Layout_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Breadcrumb_Segment_Layout);

   --  Bounding rectangle of the clickable favorite-star toggle drawn at the
   --  right end of the path field, in window pixels. Visible is False when the path
   --  bar is too narrow to reserve room for the star.
   type Path_Favorite_Star_Bounds is record
      X       : Natural := 0;
      Y       : Natural := 0;
      Width   : Natural := 0;
      Height  : Natural := 0;
      Visible : Boolean := False;
   end record;

   --  Pixel width of the caret drawn in a single-line input field.
   --
   --  @param Line_Height Text line height in pixels.
   --  @return The width in pixels: guikit's, as every field's.
   function Field_Caret_Width (Line_Height : Positive) return Natural renames Guikit.Layout.Caret_Width;

   --  The visible part of a focused single-line input: the leading bytes
   --  scrolled off its left edge and where its caret is drawn, by guikit's
   --  one scroll and caret rule (Guikit.Text_Fields.View_Of). Drawing and
   --  click-to-caret mapping both read it, so a click lands on the character
   --  drawn under it, and both lay Arabic out with the fonts the text is
   --  drawn with (Guikit.Bidi.Can_Draw_Form).
   --
   --  @param Text Field text (UTF-8).
   --  @param Cursor Caret byte offset within Text.
   --  @param Text_Width Pixel width available to the text.
   --  @param Line_Height Text line height in pixels.
   --  @return Bytes skipped and the caret's offset from the text's left edge.
   function Field_View
     (Text        : String;
      Cursor      : Natural;
      Text_Width  : Natural;
      Line_Height : Positive)
      return Guikit.Text_Fields.View
   is (Guikit.Text_Fields.View_Of
         (Text, Cursor, Text_Width, Line_Height, Field_Caret_Width (Line_Height)));

   --  Horizontal extent of a toolbar input field: the box drawn for it, which
   --  is also where a click focuses it, and inside it where the first
   --  character is drawn and how wide the text may run.
   type Field_Text_Region is record
      X           : Natural := 0;
      Width       : Natural := 0;
      --  The field's box, margins excluded.
      Field_X     : Natural := 0;
      Field_Width : Natural := 0;
   end record;

   --  Box and text extent of the path field: the box inside the toolbar's
   --  middle section's margins, the text after its padding and ending before
   --  the favorite star's reserve. Drawing, the field's click zone and click-to-caret
   --  mapping all use it, so a click lands the caret on the character drawn
   --  under it and only a click on the drawn box focuses the field.
   --
   --  @param Toolbar Toolbar section layout.
   --  @param Width Window width in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @return Path field box and text start and width in pixels.
   function Path_Field_Text_Region
     (Toolbar     : Guikit.Layout.Toolbar_Layout;
      Width       : Natural;
      Line_Height : Positive)
      return Field_Text_Region;

   --  Box and text extent of the filter field: the box after its margin,
   --  ending before the search bar's button, the text after its padding.
   --  Drawing, the field's click zone and click-to-caret mapping all use it.
   --
   --  @param Toolbar Toolbar section layout.
   --  @param Line_Height Text line height in pixels.
   --  @return Filter field box and text start and width in pixels.
   function Filter_Field_Text_Region
     (Toolbar     : Guikit.Layout.Toolbar_Layout;
      Line_Height : Positive)
      return Field_Text_Region;

   --  The room between two breadcrumb segments, the chevron in its middle:
   --  seven tenths of a character's blank on either side of it.
   --
   --  @param Line_Height Text line height in pixels.
   --  @return The width in pixels.
   function Breadcrumb_Separator_Width (Line_Height : Positive) return Positive;

   --  Calculate clickable breadcrumb segment rectangles inside the path bar.
   --
   --  Returns an empty vector while the path input is focused (edit mode). When
   --  the segments would overflow the path bar the leading segments are elided
   --  through Files.Breadcrumbs so the root and trailing components stay
   --  visible; the elision marker carries Clickable => False.
   --
   --  @param Snapshot View snapshot containing breadcrumb segments and focus.
   --  @param Width Window width in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @return Segment rectangles in left-to-right order.
   function Calculate_Breadcrumb_Layout
     (Snapshot    : View_Snapshot;
      Width       : Natural;
      Line_Height : Positive)
      return Breadcrumb_Segment_Layout_Vectors.Vector;

   --  Rectangle of the clickable favorite-star toggle at the right end of the
   --  path field. Rendering, the path-bar layout, and click hit-testing all derive the
   --  star's position from this single function so they never drift.
   --
   --  @param Width Window width in pixels.
   --  @param Toolbar_Top The toolbar's top (Toolbar_Y).
   --  @param Line_Height Text line height in pixels.
   --  @return Star bounds; Visible is False when the path bar is too narrow.
   function Path_Favorite_Star_Region
     (Width       : Natural;
      Toolbar_Top : Natural;
      Line_Height : Positive)
      return Path_Favorite_Star_Bounds;

   --  The bottom-bar view-mode switcher cells (Small / Large / Details), left to
   --  right, labelled with their short localized names. The renderer and the
   --  click hit-test share this single definition so the variable-width cells
   --  they compute agree; the renderer enriches each cell with a tooltip and
   --  enabled state.
   --
   --  @return The three view-mode segments.
   function View_Mode_Segments return Guikit.Segmented.Segment_Vectors.Vector;

   --  The command each view mode's switcher cell runs. The cells run left to
   --  right in View_Mode order (View_Mode_Cell), so drawing and the click
   --  hit-test read the same table.
   View_Mode_Commands : constant array (Files.Preference_Types.View_Mode) of Files.Commands.Registered_Command_Id :=
     [for Mode in Files.Preference_Types.View_Mode => Files.Commands.View_Command (Mode)];

   --  @param Mode A view mode.
   --  @return Its cell in View_Mode_Segments (1-based).
   function View_Mode_Cell (Mode : Files.Preference_Types.View_Mode) return Positive is
     (Files.Preference_Types.View_Mode'Pos (Mode) + 1);

   --  The bottom bar: its height and place, its status regions and the free
   --  space label.

   --  Calculate bottom-bar section and button rectangles, sizing the view-mode,
   --  sort, and info controls to their localized labels.
   --
   --  @param Width Window width in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @return Three-section bottom-bar layout.
   --  @param Sort_Field The active sort field; the sort button is sized to fit
   --    only this field's label (plus the direction indicator), not the widest.
   function Calculate_Bottom_Bar_Layout
     (Width       : Natural;
      Sort_Field  : Files.Types.Sort_Field;
      Line_Height : Positive)
      return Guikit.Layout.Bottom_Bar_Layout;

   --  Height of the bottom bar (and of each sort-menu row) at Line_Height.
   --
   --  @param Line_Height Text line height in pixels.
   --  @return Bottom bar height in pixels.
   function Bottom_Bar_Height (Line_Height : Positive) return Natural;

   --  The bottom bar's top edge in a window Height tall, 0 when the window
   --  is no taller than the bar.
   --
   --  @param Height Window height in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @return The bar's top Y in pixels.
   function Bottom_Bar_Y (Height : Natural; Line_Height : Positive) return Natural;

   --  The rendered pixel width of Free_Space_Label, or zero when there is no
   --  free field.
   --
   --  @param Snapshot The immutable view snapshot.
   --  @param Line_Height Row height in pixels, sizing the monospace cell.
   --  @return The free-space label width in pixels, or zero.
   function Free_Space_Label_Width
     (Snapshot : View_Snapshot; Line_Height : Positive) return Natural;

   --  The bottom bar's icon zoom slider sits between the status region and
   --  the Info button, when the bar has room for it beside a legible status
   --  region (Calculate_Bottom_Bar_Layout narrows the status region for it).
   --  A preview's own window has one too (Dialogs.Calculate_Preview_Bottom_Bar).

   type Zoom_Slider_Span is record
      X     : Natural := 0;
      Width : Natural := 0;
   end record;

   --  How wide a bottom bar's zoom slider is.
   --
   --  @param Line_Height Text line height.
   --  @return Its width in pixels.
   function Zoom_Slider_Width (Line_Height : Positive) return Natural is
     (Guikit.Layout.Scaled (120, Line_Height));

   Icon_Zoom_Limits : constant Zoom_Limits :=
     (Least => Files.Settings.Min_Icon_Zoom, Most => Files.Settings.Max_Icon_Zoom,
      Step => Files.Settings.Icon_Zoom_Step);

   Preview_Zoom_Limits : constant Zoom_Limits :=
     (Least => Files.Quick_Look.Least_Zoom, Most => Files.Quick_Look.Most_Zoom, Step => 5);

   --  Where the icon zoom slider is in a bottom bar.
   --
   --  @param Bottom The bottom bar's layout (Calculate_Bottom_Bar_Layout).
   --  @return The slider's span; Width 0 when the bar has no slider.
   function Zoom_Slider_Of (Bottom : Guikit.Layout.Bottom_Bar_Layout) return Zoom_Slider_Span is
     ((if Bottom.Info_Pane_X > Bottom.Info_X + Bottom.Info_Width
       then (X => Bottom.Info_X + Bottom.Info_Width, Width => Bottom.Info_Pane_X - Bottom.Info_X - Bottom.Info_Width)
       else (others => 0)));

   --  The slider's track inside its span: what a press along it maps from.
   --
   --  @param Slider The slider's span.
   --  @param Line_Height Text line height.
   --  @param Track_X Left end of the track.
   --  @param Track_Width Length of the track.
   procedure Zoom_Slider_Track
     (Slider      : Zoom_Slider_Span;
      Line_Height : Positive;
      Track_X     : out Natural;
      Track_Width : out Natural);

   --  The zoom a press or drag at X along the slider asks for: the
   --  track runs from the least zoom to the most on a scale of ratios (each
   --  stretch of the track multiplies the size alike, as the wheel's steps
   --  do), rounded to the wheel's step so 100 % can be hit.
   --
   --  @param X The pointer's x, in framebuffer pixels.
   --  @param Slider The slider's span.
   --  @param Line_Height Text line height.
   --  @param Limits The zooms the slider runs between.
   --  @return The zoom in percent, within the zoom's limits.
   function Zoom_At_X
     (X           : Integer;
      Slider      : Zoom_Slider_Span;
      Line_Height : Positive;
      Limits      : Zoom_Limits)
      return Positive;

   --  Where on the slider's track a zoom sits: Zoom_At_X's inverse.
   --
   --  @param Zoom The zoom in percent.
   --  @param Slider The slider's span.
   --  @param Line_Height Text line height.
   --  @param Limits The zooms the slider runs between.
   --  @return The x of the zoom's place on the track.
   function Zoom_Knob_X
     (Zoom        : Positive;
      Slider      : Zoom_Slider_Span;
      Line_Height : Positive;
      Limits      : Zoom_Limits)
      return Natural;

   --  Partition the bottom-bar status region into the interactive hidden-files
   --  toggle area on the left and, when a free-space field is present and there
   --  is room, a separate free-space field on the right divided by a one-pixel
   --  rule. When Free_Label_Width is zero (no free field) the toggle spans the
   --  whole region. The renderer and the click hit-test both call this so the
   --  toggle's hover/click area and the free-space field agree.
   --
   --  @param Info_X Left edge of the status region.
   --  @param Info_Width Width of the status region.
   --  @param Free_Label_Width Rendered pixel width of the free-space text, or
   --    zero when there is no free-space field.
   --  @param Toggle_Width Width of the interactive toggle area from Info_X.
   --  @param Divider_X X of the dividing rule, or zero when there is no field.
   --  @param Free_Field_X Left edge of the free-space text box, or zero.
   --  @param Free_Field_Width Width of the free-space text box, or zero.
   --  @param Free_Region_Width Width of the free-space field's interactive
   --    region, from the divider to the region's right edge, or zero.
   --  @param Line_Height Text line height used to reserve a legible count field.
   procedure Split_Status_Region
     (Info_X           : Natural;
      Info_Width       : Natural;
      Free_Label_Width : Natural;
      Toggle_Width     : out Natural;
      Divider_X        : out Natural;
      Free_Field_X     : out Natural;
      Free_Field_Width : out Natural;
      Free_Region_Width : out Natural;
      Line_Height      : Positive);

   --  The side panels: the folder tree's region and the info pane. What lies
   --  inside the tree is Layouts.Tree's.

   type Tree_Panel_Layout is record
      X          : Natural := 0;
      Y          : Natural := 0;
      Width      : Natural := 0;
      Height     : Natural := 0;
      Row_Height : Natural := 0;
      Scrollbar_Visible : Boolean := False;
      Scrollbar_X       : Natural := 0;
      Scrollbar_Y       : Natural := 0;
      Scrollbar_Thumb_Y : Natural := 0;
      Scrollbar_Width   : Natural := 0;
      Scrollbar_Height  : Natural := 0;
      Scrollbar_Track_Height : Natural := 0;
      --  Its close (X) button (Panel_Close_Button), drawn and hit alike.
      Close_Button : Close_Button_Layout;
   end record;

   --  Calculate the folder-tree sidebar panel rectangle.
   --
   --  @param Snapshot View snapshot containing tree state.
   --  @param Layout High-level window layout metrics.
   --  @param Line_Height Text line height in pixels.
   --  @return Tree sidebar panel layout.
   function Calculate_Tree_Panel_Layout
     (Snapshot    : View_Snapshot;
      Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Tree_Panel_Layout;

   --  Return the number of tree rows that fit below the title and above any
   --  destination-picker button bar.
   --
   --  @param Snapshot View snapshot containing tree-picker state.
   --  @param Layout Tree sidebar panel layout.
   --  @return Number of fully visible rows in the viewport (at least one
   --  when any content height remains).
   function Tree_Row_Capacity
     (Snapshot : View_Snapshot;
      Layout   : Tree_Panel_Layout)
      return Natural;

   --  Largest first-row offset the folder tree can take: enough rows to bring
   --  the last row fully into the panel's row capacity.
   --
   --  @param Snapshot View snapshot containing the visible tree rows.
   --  @param Layout Tree sidebar panel layout.
   --  @return Maximum scroll offset in rows; zero when every row fits.
   function Tree_Max_Scroll
     (Snapshot : View_Snapshot;
      Layout   : Tree_Panel_Layout)
      return Natural;

   type Info_Pane_Layout is record
      X                 : Natural := 0;
      Y                 : Natural := 0;
      Width             : Natural := 0;
      Height            : Natural := 0;
      Content_Height    : Natural := 0;
      Scroll_Pixels     : Natural := 0;
      Scrollbar_Visible : Boolean := False;
      Scrollbar_X       : Natural := 0;
      Scrollbar_Y       : Natural := 0;
      Scrollbar_Thumb_Y : Natural := 0;
      Scrollbar_Width   : Natural := 0;
      Scrollbar_Height  : Natural := 0;
      Scrollbar_Track_Height : Natural := 0;
      --  Its close (X) button (Panel_Close_Button), drawn and hit alike.
      Close_Button : Close_Button_Layout;
   end record;

   --  Calculate info-pane content and scrollbar geometry.
   --
   --  @param Snapshot View snapshot containing selected metadata.
   --  @param Layout High-level window layout metrics.
   --  @param Line_Height Text line height in pixels.
   --  @return Info-pane layout and scrollbar metrics.
   function Calculate_Info_Pane_Layout
     (Snapshot    : View_Snapshot;
      Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Info_Pane_Layout;

   --  Largest line offset the info pane can take, as wheel, track-click and
   --  thumb-drag handling all bound it: its viewport is the whole pane.
   --
   --  @param Info Info-pane layout.
   --  @param Line_Height Pixels scrolled per line.
   --  @return Maximum scroll offset in lines; zero when no scrollbar shows.
   function Info_Pane_Max_Scroll
     (Info        : Info_Pane_Layout;
      Line_Height : Positive)
      return Natural;

   --  The overlays and dialogs: the command palette, the settings pane, Quick
   --  Look, the label picker, the root selector and its
   --  paths, the paste conflict dialog and
   --  the paste progress. The menus' rows are Layouts.Menus'.

   --  Palette overlay geometry lives in Guikit.Layout; kept under the local
   --  name so the renderer and event code read unchanged.
   subtype Command_Palette_Layout is Guikit.Layout.Palette_Layout;

   --  Calculate command-palette search and result-section rectangles.
   --
   --  @param Layout High-level window layout metrics.
   --  @param Line_Height Text line height in pixels.
   --  @return Command-palette layout rectangles.
   function Calculate_Command_Palette_Layout
     (Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Command_Palette_Layout;

   --  The settings pane's region: the one place drawing, clicks, the wheel
   --  and the window layer's overlay take it from. In the settings' own
   --  window, whose layout has no toolbar, it is the whole window.
   --
   --  @param Layout High-level window layout metrics.
   --  @param Line_Height Text line height in pixels.
   --  @return The settings pane's rectangle.
   function Settings_Pane_Region
     (Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Guikit.Layout.Settings_Pane_Layout
   is (if Layout.Toolbar_Height = 0
       then
         (X          => 0,
          Y          => 0,
          Width      => Layout.Width,
          Height     => Layout.Height,
          Text_X     => Guikit.Layout.Scaled (Guikit.Layout.Settings_Pane_Padding, Line_Height),
          Text_Y     => Guikit.Layout.Scaled (Guikit.Layout.Settings_Pane_Padding, Line_Height),
          Text_Width =>
            (if Layout.Width > 2 * Guikit.Layout.Scaled (Guikit.Layout.Settings_Pane_Padding, Line_Height)
             then Layout.Width - 2 * Guikit.Layout.Scaled (Guikit.Layout.Settings_Pane_Padding, Line_Height)
             else 0))
       else
         Guikit.Layout.Calculate_Settings_Pane_Layout
           (Layout.Width, Layout.Height, Layout.Main_Y, Line_Height));

   --  Where the regexp helper is, in the middle of the window.
   --
   --  @param Layout The window's layout.
   --  @param Line_Height Text row height.
   --  @return Its box.
   function Regexp_Helper_Region
     (Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Guikit.Layout.Settings_Pane_Layout;

   type Root_Selector_Layout is record
      X          : Natural := 0;
      Y          : Natural := 0;
      Width      : Natural := 0;
      Height     : Natural := 0;
      Row_Height : Natural := 0;
      --  The selector's inner padding at the line height it was laid out for.
      Padding    : Natural := 8;
      --  Its close (X) button (Panel_Close_Button), drawn and hit alike.
      Close_Button : Close_Button_Layout;
   end record;

   --  Calculate root-selector dropdown rectangle: a sixth of the window wide,
   --  or as wide as its longest name needs, up to the window's width.
   --
   --  @param Snapshot View snapshot containing root selector state.
   --  @param Layout High-level window layout metrics.
   --  @param Line_Height Text line height in pixels.
   --  @return Root-selector dropdown layout.
   function Calculate_Root_Selector_Layout
     (Snapshot    : View_Snapshot;
      Layout      : Layout_Metrics;
      Line_Height : Positive)
      return Root_Selector_Layout;

   --  The whole frame: every region laid out once.

   --  Everything a frame lays out once but the per-row vectors: the window's
   --  regions, and the text bands of its two bars that every toolbar field
   --  and bottom-bar status shares.
   type Frame_Layout is record
      Layout        : Layout_Metrics;
      Main_View     : Main_View_Layout;
      Toolbar       : Guikit.Layout.Toolbar_Layout;
      Bottom        : Guikit.Layout.Bottom_Bar_Layout;
      Palette       : Command_Palette_Layout;
      Root_Selector : Root_Selector_Layout;
      Tree_Panel    : Tree_Panel_Layout;
      Info_Pane     : Info_Pane_Layout;
      Settings_Pane : Guikit.Layout.Settings_Pane_Layout;
      --  The toolbar fields' box: its top and height.
      Toolbar_Input_Y      : Natural := 0;
      Toolbar_Input_H      : Natural := 0;
      --  The band the toolbar fields' text is drawn in. The text origin is
      --  pulled up by the optical bias above the geometric centre, matching
      --  the bottom bar's centring under its top line (Bottom_Content_Y) -- the
      --  fields share the same height -- so the text reads centred in its
      --  field, aligning with the geometric-centred toolbar icons and
      --  favourite star rather than sitting a pixel low.
      Toolbar_Input_Text_Y : Natural := 0;
      Toolbar_Input_Text_H : Natural := 0;
      --  The bottom bar's top, and the band inside its padding, centred
      --  under its top line, that its text and view pictures are drawn in.
      Bottom_Y         : Natural := 0;
      Bottom_Content_Y : Natural := 0;
      Bottom_Content_H : Natural := 0;
   end record;

   --  Lay out a frame's regions and bar text bands, as Build_Frame_Commands
   --  draws them.
   --
   --  @param Snapshot View snapshot to lay out.
   --  @param Width Window width in pixels.
   --  @param Height Window height in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @return The frame's layout.
   function Calculate_Frame_Layout
     (Snapshot    : View_Snapshot;
      Width       : Natural;
      Height      : Natural;
      Line_Height : Positive)
      return Frame_Layout;

private

   --  Height of the tab bar over the toolbar, shown while a window has more
   --  than one tab.
   --
   --  @param Line_Height Text line height in pixels.
   --  @return The bar's height in pixels.
   function Tab_Bar_Height (Line_Height : Positive) return Natural;

   --  Normalize the two corner points of a marquee (rubber-band) drag into an
   --  origin-plus-extent rectangle so a drag in any direction (including up or
   --  left) yields a well-formed rectangle. Start is the press point, Current
   --  the live pointer.
   --
   --  @param Start_X Press-point x coordinate in framebuffer pixels.
   --  @param Start_Y Press-point y coordinate in framebuffer pixels.
   --  @param Current_X Live pointer x coordinate in framebuffer pixels.
   --  @param Current_Y Live pointer y coordinate in framebuffer pixels.
   --  @param X Normalized left edge.
   --  @param Y Normalized top edge.
   --  @param Width Normalized width (Current and Start x distance).
   --  @param Height Normalized height (Current and Start y distance).
   procedure Marquee_Rect
     (Start_X   : Natural;
      Start_Y   : Natural;
      Current_X : Natural;
      Current_Y : Natural;
      X         : out Natural;
      Y         : out Natural;
      Width     : out Natural;
      Height    : out Natural);

   --  The inset of a modal dialog's content from its frame: 12 px at
   --  Guikit.Layout.Reference_Line_Height, scaled with the text.
   --
   --  @param Line_Height The line height in use.
   --  @return The inset in pixels.
   function Dialog_Padding (Line_Height : Positive) return Natural is
     (Guikit.Layout.Scaled (12, Line_Height));

   --  Height of the Choose/Cancel footer the tree panel reserves in pick
   --  mode; zero otherwise or when the panel is too short to spare a row.
   --  Here for the panel's region and for its rows (Layouts.Tree).
   --
   --  @param Snapshot View snapshot laid out.
   --  @param Layout The tree panel's region.
   --  @return The footer's height in pixels.
   function Tree_Footer_Height
     (Snapshot : View_Snapshot;
      Layout   : Tree_Panel_Layout)
      return Natural is
     (if Snapshot.Tree_Pick_Active
        and then Layout.Width > 0
        and then Layout.Row_Height > 0
        and then Layout.Height > Guikit.Layout.Saturating_Multiply (Layout.Row_Height, 2)
      then Layout.Row_Height
      else 0);

   --  Used only by the parent's own bodies (placing items and the wheel).

   --  Lay out the visible detail columns left to right across the row content
   --  area (see the body for the sizing rules). The sticky header, the header
   --  hit-tests, and every item row share it so their columns always align.
   --
   --  @param Visible Per-column visibility flags.
   --  @param Widths Per-column customized widths in reference units (pixels at
   --  Guikit.Layout.Reference_Line_Height, scaled to Line_Height here; zero
   --  means default).
   --  @param Order Left-to-right permutation of the columns (name pinned first).
   --  @param Content_X Left edge of the detail content area.
   --  @param Content_W Width of the detail content area.
   --  @param Line_Height The rows' text line height in pixels (Item_Line_Height).
   --  @param Pad Row content padding applied before the icon gutter.
   --  @return Per-column geometry for the visible columns.
   function Compute_Detail_Columns
     (Visible     : Files.Preference_Types.Detail_Column_Visibility;
      Widths      : Files.Preference_Types.Detail_Column_Widths;
      Order       : Files.Preference_Types.Detail_Column_Order;
      Content_X   : Natural;
      Content_W   : Natural;
      Line_Height : Positive;
      Pad         : Natural)
      return Detail_Column_Geometry_Array;

   --  The columns beside the name while search results are shown: the folder
   --  each is in and, of a content search, where something was found in it.
   --  They take the larger part of the name's room, and no setting.
   --
   --  @param Snapshot The view shown.
   --  @param Line_Height The rows' text line height in pixels.
   --  @param Columns The columns laid out; the name's gives the room.
   --  @param Folder The folder's column; not Visible for any other view, or
   --    where the name has no room to give.
   --  @param Found The place's column; not Visible for any other search
   --    either. It is given room before the folder.
   procedure Place_Result_Columns
     (Snapshot    : View_Snapshot;
      Line_Height : Positive;
      Columns     : in out Detail_Column_Geometry_Array;
      Folder      : out Detail_Column_Geometry;
      Found       : out Detail_Column_Geometry);

   --  The fewest main-view scroll lines the drawing turns into the row
   --  boundary Target (pixels), or into the exact end when Target is the
   --  maximum. The view draws its offset snapped down to whole row periods,
   --  except that lines reaching the last pixel draw at the exact end; so
   --  moving Up to a Target short of the end takes one line less, which
   --  snaps to the row at or above Target. Rows lower than a line cannot be
   --  hit exactly: then Up rounds down and down rounds up, so the drawn
   --  offset never passes Target in the direction of travel's far side.
   --  The wheel and revealing an item both ask this, so they agree.
   --
   --  @param Main Main-view layout (row period, drawn offset, maximum).
   --  @param Line_Height Text line height in pixels.
   --  @param Target Wanted pixel offset: a row boundary, or the maximum.
   --  @param Up Whether the view is moving towards the top.
   --  @return Scroll position in lines.
   function Lines_For_Offset
     (Main        : Main_View_Layout;
      Line_Height : Positive;
      Target      : Natural;
      Up          : Boolean)
      return Natural;

   --  Inset of the path input box inside its toolbar section, scaled with the
   --  text (guikit's margin, which also spaces the filter box from the path
   --  box and from the scope chip: the filter box starts at its section's
   --  edge, Guikit.Layout.Filter_Input_Field_X). Drawing, breadcrumb layout and click-to-caret
   --  mapping must all use it, or a click lands the caret beside the
   --  character it was aimed at.
   --
   --  @param Line_Height Text line height in pixels.
   --  @return The inset in pixels.
   function Toolbar_Field_Margin (Line_Height : Positive) return Natural
     renames Guikit.Layout.Toolbar_Field_Margin;

   --  Horizontal space reserved at the right of the path field's interior for
   --  the favorite star, in pixels. Breadcrumbs and the editable path end
   --  this many pixels earlier so they never overlap the star.
   --
   --  @param Width Window width in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @return Reserved width in pixels, or zero when the star is not shown.
   function Path_Star_Reserve
     (Width       : Natural;
      Line_Height : Positive)
      return Natural;

   --  Height of the details-view sticky column header: one text line plus the
   --  row padding above and below, clamped to the content height -- the
   --  grid's own (Guikit.Item_Grid.Details_Header_Height), which its
   --  placement leaves above the rows. The header drawing, its click
   --  hit-tests, and the main-view scroll viewport share it.
   --
   --  @param Content_H Height of the main content rectangle.
   --  @param Line_Height Text line height in pixels.
   --  @return Header height in pixels.
   function Details_Header_Height
     (Content_H   : Natural;
      Line_Height : Positive)
      return Natural;

end Files.Rendering.Layouts;
