with Files.UI_Types;
with Files.Model.Tabs;
with Files.Session;
with Files.Preference_Types;
with Glfw.Windows.Drop.Paths;
with Glfw.Windows.Full_Screen;
with Files.Model;
with Files.Application.Window_Policy;
with Guikit.Layout;
with Guikit.Item_Grid;
with Guikit.Vulkan;
with Glfw;
with Glfw.Input.Mouse;

private with Ada.Containers.Vectors;
private with Ada.Exceptions;
private with Ada.Real_Time;
private with Ada.Strings.Unbounded;
private with A11y.Hosts;
private with Files.Application.Film_Pictures;
private with Files.Commands;
private with Files.Drop_Events;
private with Files.Input_Actions;
private with Files.Overlays;
private with Files.Refresh.Watch;
private with Files.Rendering;
private with Files.Rendering.Text;
private with Files.Application.Snapshot_Slots;
private with Files.Settings;
private with Files.Sound_Types;
private with Files.Types;
private with Glfw.Input.Keys;
private with Glfw.Windows;
private with Guikit.Draw;
private with Guikit.Input;
private with Guikit.Input.Mouse_Buttons;

--  GLFW-backed desktop window session for resolved startup windows.
package Files.Application.Windows is
   Desktop_Error : exception;

   --  What this host offers a desktop run, found without opening a window.
   subtype Desktop_Capabilities is Files.Application.Window_Policy.Desktop_Capabilities;

   --  Create one GLFW window for each startup window and run until all close.
   --
   --  If GLFW cannot initialize or a native window cannot be created, this
   --  raises Desktop_Error after releasing any windows already created.
   --
   --  @param Startup Startup result containing window models to open.
   procedure Run
     (Startup : Startup_Result);

private

   --  Stop a closing window's helpers without waiting for filesystem I/O:
   --  its jobs through Controller.Release_Jobs (which cancels them and keeps
   --  a paste's progress), then its folder watch.
   --  @param Model Closing window whose transfer, operation and refresh sessions to release.
   --  @param Watch Closing window's native notification session to release.
   procedure Release_Window_Jobs
     (Model : in out Files.Model.Window_Model;
      Watch : in out Files.Refresh.Watch.Watch_Session);

   --  Return desktop runtime capabilities observable without opening a window.
   --
   --  @return Display, Vulkan, and smoke-test readiness flags.
   function Runtime_Capabilities return Desktop_Capabilities;

   --  Return whether a live desktop display appears available.
   --
   --  @return True when the environment advertises a display/session endpoint.
   function Live_Display_Available return Boolean;

   --  Return whether Vulkan support is advertised by GLFW.
   --
   --  @return True when GLFW reports Vulkan support after initialization.
   function Vulkan_Runtime_Available return Boolean;
   --  The window session's internals, shared with the smoke harness
   --  (Files.Application.Windows.Smoke), which drives real windows through
   --  the same input and render steps the event loop takes.

   --  Keyboard input in arrival order. Draining key presses and typed text as
   --  separate batches ran them out of order: text typed before Enter in a
   --  fast burst reached the field after Enter had committed it, and a
   --  shortcut's own character could swallow text typed around it.
   type Input_Event_Kind is (Key_Press_Event, Text_Event);

   type Input_Event is record
      Kind      : Input_Event_Kind := Text_Event;
      Key       : Guikit.Input.Key_Code := Guikit.Input.Key_Escape;
      --  Modifiers held when the key went down, not when the queue drains.
      Modifiers : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers;
      Text      : Ada.Strings.Unbounded.Unbounded_String;
      --  Text produced by the key press just before it (its own character),
      --  which a consumed shortcut discards.
      Parallel  : Boolean := False;
      --  A held key's repeat, not a press.
      Repeated  : Boolean := False;
      --  The repeat of a key that does not repeat (Window_Policy.Key_Repeats):
      --  the key itself does nothing again, and its character is typing only
      --  in a text field (Window_Policy.Held_Key_Types) -- a held letter in the
      --  rename field repeats, a held Space in the grid previews once.
      Inert_Repeat : Boolean := False;
   end record;

   package Input_Event_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Input_Event);

   Max_Pending_Input_Events : constant := 256;

   type Desktop_Window is new Glfw.Windows.Window and Glfw.Windows.Drop.Paths.Receiver with record
      Pending_Input : Input_Event_Vectors.Vector;
      --  True between a tracked key press and the next callback, so that
      --  callback's character is known to be the press's own.
      Last_Was_Tracked_Press : Boolean := False;
      --  True between a key press the queue had no room for and the next
      --  callback: that press's character is dropped with it, so a shortcut
      --  whose key was lost does not type its letter into a field.
      Drop_Next_Character : Boolean := False;
      --  A repeating key is held down: from its first repeat to its release.
      --  A settings change its repeats made is written once it is let go.
      Key_Held : Boolean := False;
      Pending_Scroll : Integer := 0;
      Pending_Scroll_Remainder : Long_Float := 0.0;
      --  Mouse button changes in arrival order, each with where it happened
      --  and the modifiers held then; Handle_Mouse drains them in order.
      Pending_Mouse : Guikit.Input.Mouse_Buttons.Button_Event_Vectors.Vector;
      --  Middle presses, which act on the tab bar and drag a preview's image
      --  or page (Handle_Mouse).
      Pending_Middle : Guikit.Input.Mouse_Buttons.Button_Event_Vectors.Vector;
      Last_Mouse_X : Glfw.Input.Mouse.Coordinate := 0.0;
      Last_Mouse_Y : Glfw.Input.Mouse.Coordinate := 0.0;
      Drag_Start_X : Glfw.Input.Mouse.Coordinate := 0.0;
      Drag_Start_Y : Glfw.Input.Mouse.Coordinate := 0.0;
      Left_Mouse_Down : Boolean := False;
      Middle_Mouse_Down : Boolean := False;
      Drag_Moved : Boolean := False;
      --  False from the window system's report that the pointer left the
      --  window until it reports it back. Wayland sends no motion outside the
      --  window, so the last position read stays inside it and would keep
      --  the row under it hovered.
      Pointer_Inside : Boolean := True;
      --  When it last came in: where a tab let go outside its window went,
      --  on a system that does not tell where windows are (Host_Tabs).
      Entered_At : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
      --  Where the smoke scenario puts the pointer, in window coordinates,
      --  instead of where the window system has it (Gestures.Read_Cursor):
      --  the user's own is not moved, nor need the window have the focus.
      Pointer_Placed : Boolean := False;
      Placed_Down : Boolean := False;
      Placed_X, Placed_Y : Glfw.Input.Mouse.Coordinate := 0.0;
      --  Window pixels per drawn pixel (Window_Policy.Window_Drag_Scale),
      --  as the last pass read the window: what the pointer's travel in
      --  window coordinates is measured against.
      Drag_Scale : Float := 1.0;
      --  Time of the last accepted left-button press, for bounce rejection: a
      --  failing mouse switch (or an un-debounced compositor) can emit a spurious
      --  second press within a few ms of the real one, which double-fires the
      --  click -- for a toggle toolbar icon that cancels out and looks like the
      --  click "did nothing". See Guikit.Input.Mouse_Buttons.Left_Press_Debounce.
      Last_Left_Press_Time : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
      Drop_Source : Files.Drop_Events.Drop_Event_Source;
   end record;

   --  Paths dropped on the window, queued for the loop to import.
   overriding procedure Receive
     (Into    : in out Desktop_Window;
      Dropped : Glfw.Windows.Drop.Paths.Path_Vectors.Vector);

   overriding procedure Failed
     (Into       : in out Desktop_Window;
      Occurrence : Ada.Exceptions.Exception_Occurrence);

   --  The window-system callbacks below run from GLFW's C callbacks, so each
   --  ends in a handler that notes an exception (Note_Event_Loop) and returns
   --  rather than let it unwind into C. They do not extend
   --  Guikit.Input.Pending.Pending_Window: files coalesces typing, ties a
   --  key's own character to its press, and tracks drags and right-clicks,
   --  which that window's queue has no place for.
   overriding procedure Character_Entered
     (Object : not null access Desktop_Window;
      Char   : Wide_Wide_Character);

   overriding procedure Key_Changed
     (Object   : not null access Desktop_Window;
      Key      : Glfw.Input.Keys.Key;
      Scancode : Glfw.Input.Keys.Scancode;
      Action   : Glfw.Input.Keys.Action;
      Mods     : Glfw.Input.Keys.Modifiers);

   overriding procedure Mouse_Scrolled
     (Object : not null access Desktop_Window;
      X      : Glfw.Input.Mouse.Scroll_Offset;
      Y      : Glfw.Input.Mouse.Scroll_Offset);

   overriding procedure Mouse_Button_Changed
     (Object : not null access Desktop_Window;
      Button : Glfw.Input.Mouse.Button;
      State  : Glfw.Input.Button_State;
      Mods   : Glfw.Input.Keys.Modifiers);

   overriding procedure Mouse_Position_Changed
     (Object : not null access Desktop_Window;
      X      : Glfw.Input.Mouse.Coordinate;
      Y      : Glfw.Input.Mouse.Coordinate);

   --  Record whether the pointer is over the window, so the hover is dropped
   --  when it leaves.
   --
   --  @param Object Window the pointer entered or left.
   --  @param Action Whether it entered or left.
   overriding procedure Mouse_Entered
     (Object : not null access Desktop_Window;
      Action : Glfw.Input.Mouse.Enter_Action);

   --  Draw the window when the window system asks for it. A resize or move
   --  by dragging runs inside the wait for events on Windows and macOS, so
   --  the loop draws nothing until the drag ends and the system stretches
   --  the last frame meanwhile; drawing here keeps the content at its size.
   --
   --  @param Object Window to draw.
   overriding procedure Refresh (Object : not null access Desktop_Window);

   type Window_Access is access all Desktop_Window;

   --  Input timers run on the monotonic clock: the wall clock can step back
   --  (NTP, VM resume), which would make every press look like a bounce or a
   --  double click and stall repeat and polling. Never is the "no event yet"
   --  stamp; a timer is due once Now >= Stamp + Span, which a Never stamp
   --  always is (subtracting Never instead would overflow the Time_Span).
   Never : constant Ada.Real_Time.Time := Ada.Real_Time.Time_First;

   --  A window keeps two view snapshots (see Files.Application.Snapshot_Slots).
   subtype Snapshot_Slot is Files.Application.Snapshot_Slots.Snapshot_Slot;
   use type Snapshot_Slot;

   --  One window-layer overlay's draw commands (command palette or settings
   --  panel), as merged over the cached frame. Kept from the last present,
   --  an unchanged overlay is not presented again.
   type Overlay_Commands is record
      Shown         : Boolean := False;
      Rectangles    : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text          : Guikit.Draw.Text_Command_Vectors.Vector;
      Icons         : Guikit.Draw.Icon_Command_Vectors.Vector;
      Accessibility : Guikit.Draw.Accessibility_Node_Vectors.Vector;
   end record;

   --  The overlays the window merges over its frame, compared as one with
   --  those last presented: one added here is presented as it changes.
   type Window_Overlays is record
      Palette  : Overlay_Commands;
      Settings : Overlay_Commands;
      Regexp   : Overlay_Commands;
   end record;

   --  What a window-layer overlay's commands are built from: the model (the
   --  palette's query and selection, the settings panel's state and draft),
   --  the window's live settings (their revision, Files.Model.Settings_Revision,
   --  which a theme change moves too -- the commands carry colour roles the
   --  frame's palette resolves when it is submitted), the overlay's region
   --  and line height, its focus and the pointer over it (-1 off the
   --  overlay, and always for the palette, which draws no hover). The
   --  commands are rebuilt only when this moves, or when the window adopts
   --  another window's settings (Share_Settings_From).
   type Overlay_Inputs is record
      Model_Revision    : Natural := 0;
      Overlay_Revision  : Natural := 0;
      Settings_Revision : Natural := 0;
      Region            : Files.Overlays.Overlay_Region;
      Focused           : Boolean := False;
      Hover_X           : Integer := -1;
      Hover_Y           : Integer := -1;
      --  The pointer has rested for a tooltip (Pointer_State.Tooltip_Ready).
      Tooltip_Ready     : Boolean := True;
   end record;

   --  Everything besides the snapshot that a frame is built from: its size
   --  and the pointer. A frame is rebuilt only when these or the snapshot
   --  change, compared as one record.
   type Frame_Inputs is record
      Width       : Natural := 0;
      Height      : Natural := 0;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height;
      Pointer     : Files.Rendering.Pointer_State := Files.Rendering.No_Pointer;
   end record;

   --  Details-header column-resize drag state, owned by the shell exactly like
   --  the scrollbar drag. Active gates a live resize; Target names the column,
   --  Origin_X the separator edge, and Origin_W the column's width when the
   --  drag began, so each move sets width = origin +/- pointer delta. Changed
   --  records that a move resized the column in memory, so the drag's end
   --  writes the settings once.
   type Column_Resize_Drag is record
      Active   : Boolean := False;
      Changed  : Boolean := False;
      Target   : Files.Preference_Types.Detail_Column := Files.Preference_Types.Modified_Column;
      Origin_X : Integer := 0;
      Origin_W : Natural := 0;
   end record;

   --  Details-header column-reorder drag state, owned by the shell like the
   --  resize drag. Active gates a live reorder; Target names the dragged
   --  column, Origin_X the press x, Started records whether the pointer has
   --  crossed the drag threshold (distinguishing a reorder from a sort click),
   --  and Sort the sort to apply on a click without a drag.
   type Column_Reorder_Drag is record
      Active   : Boolean := False;
      Target   : Files.Preference_Types.Detail_Column := Files.Preference_Types.Modified_Column;
      Origin_X : Integer := 0;
      Started  : Boolean := False;
      Sort     : Files.Commands.Command_Id := Files.Commands.No_Command;
   end record;

   --  Rubber-band (marquee) selection drag state, owned by the shell like the
   --  drags above. Active gates the gesture; Origin_X/Y is the press point;
   --  Moved records whether the pointer crossed the drag threshold (below it a
   --  press is a plain empty-space click that leaves the selection untouched);
   --  Additive unions with Base (the selection captured at press) for a
   --  Ctrl/Shift marquee; Rect_* is the live rectangle surfaced to the
   --  renderer while Active.
   type Marquee_Drag_State is record
      Active   : Boolean := False;
      Origin_X : Integer := 0;
      Origin_Y : Integer := 0;
      Moved    : Boolean := False;
      Additive : Boolean := False;
      Base     : Files.Types.String_Vectors.Vector;
      --  Base's visible rows, worked out at the first additive move and kept
      --  while the model's Visible_Rows_Key is Base_Rows_Key: a drag over a
      --  large folder does not walk every row on each move.
      Base_Rows       : Guikit.Item_Grid.Visible_Index_Vectors.Vector;
      Base_Rows_Known : Boolean := False;
      Base_Rows_Key   : Natural := 0;
      Rect_X   : Natural := 0;
      Rect_Y   : Natural := 0;
      Rect_W   : Natural := 0;
      Rect_H   : Natural := 0;
      --  Where the last pass found the cursor and the scroll, and whether it
      --  auto-scrolled: with neither moved and no scroll under way, the band
      --  and its selection are what they were, and the pass does nothing.
      Last_X        : Integer := Integer'First;
      Last_Y        : Integer := Integer'First;
      Last_Scroll   : Natural := 0;
      Auto_Scrolled : Boolean := False;
      --  The main view's scroll offset, in pixels, that Origin_Y is a screen
      --  point for: each pass shifts the origin by the change since.
      Scroll_Pixels : Natural := 0;
   end record;

   --  A window's tabs' models (Runtime_Window.Tabs).
   package Model_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Files.Model.Window_Model,
      "="          => Files.Model."=");

   --  The settings each tab last took in (Runtime_Window.Tab_Settings).
   package Settings_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Files.Settings.Settings_Model,
      "="          => Files.Settings."=");

   --  A closed tab, to open again, and its place among the tabs.
   type Closed_Tab is record
      Kept     : Files.Model.Tabs.Kept_Tab;
      At_Place : Positive := 1;
   end record;

   package Closed_Tab_Vectors is new Ada.Containers.Vectors (Positive, Closed_Tab);

   --  How many closed tabs a window keeps; past it the oldest is forgotten.
   Max_Closed_Tabs : constant := 25;

   --  Where a dragged tab was let go outside its window, in that window's
   --  coordinates, and when.
   type Tab_Let_Go is record
      Outside : Boolean := False;
      X, Y    : Glfw.Input.Mouse.Coordinate := 0.0;
      At_Time : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
   end record;

   --  How a tab bar is scrolled: the first tab it shows, and what it was
   --  last laid out for. When that changes (another tab shown, one opened or
   --  closed, the window resized) the shown tab is brought into view;
   --  otherwise the bar stays where the user scrolled it.
   type Tab_Scroll is record
      First  : Positive := 1;
      Active : Natural := 0;
      Count  : Natural := 0;
      Shown  : Natural := 0;
   end record;

   --  The pane of a split window that is not the active one: its model and
   --  tabs as Panes.Switch swaps them out of Runtime_Window, and its own
   --  snapshots and last frame, drawn beside the active pane.
   type Pane_Holder is record
      Model        : Files.Model.Window_Model;
      Settings     : Files.Settings.Settings_Model;
      Tabs         : Model_Vectors.Vector;
      Active_Tab   : Positive := 1;
      Tab_Bar      : Tab_Scroll;
      Tab_Settings : Settings_Vectors.Vector;
      View         : Files.Application.Snapshot_Slots.View_Slots;
      Row_Texts    : Files.Rendering.Row_Text_Cache;
      Frame        : Files.Rendering.Frame_Commands;
      Frame_Valid  : Boolean := False;
      --  The model's revision its frame was built at, and when.
      Drawn_Revision : Natural := 0;
      Drawn_At     : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
      Last_Refresh : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
   end record;

   type Runtime_Window is record
      Handle          : Window_Access;
      --  The window's one key: its off-thread reads and its part of the
      --  screen reader's tree are keyed by it.
      Key             : Files.Application.Window_Key := 0;
      Model           : Files.Model.Window_Model;
      --  The window shows an extracted text: the work's folder, which goes
      --  with the window (Files.Extracting.Discard).
      Text_Work       : Ada.Strings.Unbounded.Unbounded_String;
      Settings        : Files.Settings.Settings_Model;
      --  The model's settings revision (Files.Model.Settings_Revision) as of
      --  the last cross-window sync; a difference means this window changed
      --  its settings since (see Sync_Settings_Across_Windows).
      Synced_Settings_Revision : Natural := 0;
      --  The window is about to close (asked to, or the application is
      --  ending; Release_Closed_Windows and Release_All mark it before any
      --  window is released): it only takes another window's settings,
      --  following none of them (Share_Settings_From).
      Closing         : Boolean := False;
      Settings_Path   : Ada.Strings.Unbounded.Unbounded_String;
      Drag_Source_Index : Natural := 0;
      --  The dragged item's path, and the rows revision Drag_Source_Index
      --  was found at: the index is found again by the path when the rows
      --  move mid-drag (Resolve_Drag_Source).
      Drag_Source_Path  : Ada.Strings.Unbounded.Unbounded_String;
      Drag_Source_Rows  : Natural := 0;
      --  Where the left button last went down, in framebuffer pixels: a
      --  control is drawn pressed only where the press began.
      Press_X, Press_Y : Natural := 0;
      --  Full screen as last carried out for the model (Sync_Full_Screen),
      --  and where the window was before it.
      Full_Screen_Applied : Boolean := False;
      Windowed_Place      : Glfw.Windows.Full_Screen.Windowed_Place;
      Scrollbar_Drag_Target : Files.Input_Actions.Scroll_Target := Files.Input_Actions.No_Scroll_Target;
      Scrollbar_Drag_Anchor : Integer := 0;
      --  A previewed image dragged: the place of it the button went down on.
      Image_Drag_X, Image_Drag_Y : Natural := 0;
      --  The middle button drags it, not the left.
      Image_Drag_Middle : Boolean := False;
      --  The three drags the shell owns besides the scrollbar's.
      Column_Resize   : Column_Resize_Drag;
      --  The bottom bar's icon zoom slider is held (Gestures).
      Zoom_Slider_Held : Boolean := False;
      --  The slider held of a preview's sound bar.
      Sound_Slider    : Files.Sound_Types.Sound_Slider := Files.Sound_Types.No_Slider;
      --  The picture of the film previewed (Window_Polls.Poll_Sound).
      Film            : Files.Application.Film_Pictures.Film_View;
      --  When the wheel zoomed or a held key last repeated: what they put
      --  in force (the model notes the deferred save) is written once they
      --  have rested, Window_Policy.Held_Save_Due (or the window closes):
      --  one durable write per gesture, not one per wheel step or repeat.
      Held_At         : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
      Column_Reorder  : Column_Reorder_Drag;
      Marquee         : Marquee_Drag_State;
      --  The text field the left button went down in and is still held over:
      --  the pointer's moves select its text (Gestures). Focus_None when no
      --  such press is held. A rename field is the visible item
      --  Rename_Select_Item's. Field_Select_Moved: the pointer has left where
      --  it was pressed; until then it selects nothing, as a field focused by
      --  the press may be drawn scrolled otherwise.
      Field_Select       : Files.UI_Types.Focus_Target := Files.UI_Types.Focus_None;
      Field_Select_Moved : Boolean := False;
      Rename_Select_Item : Natural := 0;
      --  The caret offset that drag last asked for, so a pointer at rest
      --  asks for nothing.
      Rename_Select_Last : Natural := 0;
      --  The text field last clicked, a rename field's item and when: a
      --  second click on it soon after selects the word under it.
      Field_Click        : Files.UI_Types.Focus_Target := Files.UI_Types.Focus_None;
      Rename_Click_Item  : Natural := 0;
      Rename_Click_Time  : Ada.Real_Time.Time := Never;
      --  The left button went down on a preview's text and is still held:
      --  the pointer's moves select on from there (Gestures). Which preview,
      --  and where the pointer and its scroll were at the last move followed.
      Preview_Select        : Boolean := False;
      Preview_Select_Path   : Ada.Strings.Unbounded.Unbounded_String;
      Preview_Select_X, Preview_Select_Y : Natural := 0;
      Preview_Select_Scroll : Natural := 0;
      --  When the drag next scrolls the text on past an edge.
      Preview_Scroll_At     : Ada.Real_Time.Time := Never;
      --  The presses on a preview's text so far in a row (Click_In_Row), and
      --  when and where the last was.
      Preview_Clicks        : Natural := 0;
      Preview_Click_Time    : Ada.Real_Time.Time := Never;
      Preview_Click_X, Preview_Click_Y : Natural := 0;
      Last_Click_Item : Natural := 0;
      Last_Click_Path : Ada.Strings.Unbounded.Unbounded_String;
      Last_Click_Time : Ada.Real_Time.Time := Never;
      --  A press on part of a selection, held back until its release shows
      --  whether it began a drag of the whole selection.
      Deferred_Click_Pending : Boolean := False;
      Deferred_Click         : Files.Input_Actions.Input_Action;
      --  The deferred click's item, found again by path at release: a
      --  refresh in between can move it to another row or remove it.
      Deferred_Click_Path    : Ada.Strings.Unbounded.Unbounded_String;
      Deferred_Modifiers     : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers;
      --  Monotonic time of the last grid type-ahead keystroke; the event loop clears
      --  the pending prefix once Window_Policy.Type_Ahead_Expired says so, so a
      --  fresh keystroke after a pause starts a new prefix.
      Type_Ahead_Input_At : Ada.Real_Time.Time := Never;
      --  The window's text: its fonts, a failed load's retry, its glyphs.
      Text            : Files.Rendering.Text.Window_Text;
      --  The size text is drawn at, in framebuffer pixels: the setting's
      --  size times Pixel_Ratio, the display's scale (Window_Policy.
      --  Display_Scale: 2.0 on a Retina display, 1.5 on a Windows display
      --  at 150%), so text keeps its size on screen.
      Font_Pixel_Size : Positive := 16;
      --  The font setting the window's text was last loaded for.
      Font_Setting    : Ada.Strings.Unbounded.Unbounded_String;
      Pixel_Ratio     : Float := 1.0;
      --  When the trash was last looked through for what is too old, and for
      --  what age (Settings.Trash_Days; 0 until it was).
      Trash_Checked      : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
      Trash_Checked_Days : Files.Settings.Trash_Age := 0;
      --  The window system's content scale, read again when the count of
      --  scale changes (Glfw.Windows.Content_Scale.Changes) moves past
      --  Scale_Changes_Seen; Content_Read is False until it is first read.
      Content_Scale      : Float := 1.0;
      Scale_Changes_Seen : Natural := 0;
      Content_Read       : Boolean := False;
      --  The window title last set.
      Shown_Title : Ada.Strings.Unbounded.Unbounded_String;
      Vulkan          : Guikit.Vulkan.Vulkan_Renderer;
      Shown           : Boolean := False;
      --  Frames Vulkan did not present (FILES_DIAGNOSTICS traces them).
      Fallback_Frames : Natural := 0;
      --  Frame command caching: when none of the rendering inputs change
      --  between two Render_Window calls, skip the expensive layout and
      --  Build_Frame_Commands rebuild and reuse the previously built data.
      Frame_Cache_Valid    : Boolean := False;
      --  Present-gate state: whether we have presented at least once, and the
      --  overlays of the last presented frame (kept when an overlay was built
      --  or dropped, the only times it can differ). A frame is re-presented only
      --  when its commands or an overlay's changed (opened, closed, typed in,
      --  hovered), or the text is not yet settled -- otherwise the identical
      --  frame is left on screen and the whole submit/present path is skipped.
      Presented_Once             : Boolean := False;
      --  When it last put a new picture on screen (Return_Memory).
      Presented_At               : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
      Last_Overlays              : Window_Overlays;
      --  Each overlay's commands while it is shown (Shown False otherwise),
      --  the inputs they were built from, and whether they were built since
      --  it was last hidden: an idle overlay is not rebuilt every loop pass.
      Overlays                   : Window_Overlays;
      Palette_Overlay_From       : Overlay_Inputs;
      Palette_Overlay_Built      : Boolean := False;
      Settings_Overlay_From      : Overlay_Inputs;
      Settings_Overlay_Built     : Boolean := False;
      Regexp_Overlay_From        : Overlay_Inputs;
      Regexp_Overlay_Built       : Boolean := False;
      --  Frames still owed a present after the last visible change (grace window,
      --  see Present_Grace_Frames). Nonzero keeps us presenting every frame so
      --  interaction stays paced to the display; it decays to zero when idle and
      --  the present gate may then skip.
      Present_Grace              : Natural := 0;
      --  The window's view snapshots, current and drawn, and what keeps them
      --  current (Files.Application.Snapshot_Slots; Refresh_Snapshot refreshes them).
      View                 : Files.Application.Snapshot_Slots.View_Slots;
      Cached_Frame         : Files.Rendering.Frame_Commands;
      --  The Details rows' texts Cached_Frame was drawn with, kept for the
      --  next frame drawn from the same snapshot build (a pointer move).
      Row_Texts            : Files.Rendering.Row_Text_Cache;
      --  The pointer and size inputs Cached_Frame was built for. The time
      --  it shows is its snapshot's (View_Snapshot.Now).
      Cached_Inputs        : Frame_Inputs;
      --  What is shown when it is not Cached_Frame itself: Cached_Frame with
      --  the overlays merged in and, in a right-to-left layout, reflected.
      --  Valid while it was made from the frame and overlays shown now, in
      --  the direction Shown_Frame_Mirrored says (Present_Frame keeps it).
      Shown_Frame          : Files.Rendering.Frame_Commands;
      Shown_Frame_Valid    : Boolean := False;
      Shown_Frame_Mirrored : Boolean := False;
      Last_Glyph_Count : Natural := 0;
      --  Glyphs of the last frame no font drew (FILES_DIAGNOSTICS traces it).
      Last_Missing_Glyph_Count : Natural := 0;
      Last_Present_Status : Guikit.Vulkan.Vulkan_Status :=
        Guikit.Vulkan.Vulkan_Not_Initialized;
      Last_Watch_Poll : Ada.Real_Time.Time := Never;
      --  When thumbnails made by a running read were last looked for.
      Last_Thumbnail_Poll : Ada.Real_Time.Time := Never;
      --  Where the pointer came to rest, and since when: a tooltip shows
      --  once it has stayed near there for Tooltip_Delay.
      Rest_X     : Natural := 0;
      Rest_Y     : Natural := 0;
      Rest_Since : Ada.Real_Time.Time := Never;
      --  Whether the pointer shows the left-right resize arrows: over a
      --  details-header column edge, or while one is dragged. Shape_X and
      --  Shape_Y are where that was last worked out, so a still pointer
      --  costs no layout.
      Resize_Pointer : Boolean := False;
      Shape_X, Shape_Y : Integer := -1;
      Watch : Files.Refresh.Watch.Watch_Session;
      --  How often the watch and the timed re-read may reload the folder.
      Watch_Pacing : Files.Refresh.Watch.Watch_Pacer;
      --  The window's tabs, when it has more than one: each tab's model in
      --  order, and which is shown. The shown tab's is Model, and its place
      --  here a stale copy no one reads (Host_Tabs swaps it in and out).
      Tabs       : Model_Vectors.Vector;
      Active_Tab : Positive := 1;
      Tab_Bar    : Tab_Scroll;
      --  The settings each hidden tab last took in: shown again, it takes
      --  in what changed since.
      Tab_Settings : Settings_Vectors.Vector;
      --  The tabs closed in the window, in either pane, the last one last.
      Closed_Tabs : Closed_Tab_Vectors.Vector;
      --  None of their folders was there as the tab menu opened, so it
      --  offers none; looked at again each time it opens.
      Closed_Are_Gone : Boolean := False;
      --  The tabs a restored session opens (Files.Session), the window's own
      --  first, and which of them was shown.
      Restore_Tabs   : Files.Model.Tabs.Kept_Vectors.Vector;
      Restore_Active : Natural := 0;
      --  Split when the session ended: the right pane's tabs, the shown one,
      --  and whether that pane was in use (Files.Session).
      Restore_Pane         : Files.Model.Tabs.Kept_Vectors.Vector;
      Restore_Pane_Active  : Positive := 1;
      Restore_Pane_Focused : Boolean := False;
      --  The tabs closed in it, taken into Closed_Tabs as it opens.
      Restore_Closed       : Files.Session.Closed_Vectors.Vector;
      --  The saved search it is to open, until it did; "" for none.
      Search               : Ada.Strings.Unbounded.Unbounded_String;
      --  The tab a press on the tab bar went down on, while the button is
      --  down: a release elsewhere on the bar moves it there, one well off
      --  the bar moves it into a window of its own, or into another window
      --  when let go over that one's tab bar or toolbar.
      Tab_Drag       : Natural := 0;
      --  When a tab held over a scroll button of the bar scrolls it next.
      Tab_Scroll_At  : Ada.Real_Time.Time := Ada.Real_Time.Time_Last;
      --  Where a dragged tab was let go outside the window.
      Tab_Off        : Tab_Let_Go;
      --  Another window's tab is dragged over this one: where it would come
      --  in among the tabs, 0 for none (Host_Tabs).
      Join_Mark      : Natural := 0;
      --  When the window last had the keyboard: of two under a point, the
      --  later one is taken to be on top.
      Focused_At     : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
      --  Two panes side by side (F3): the active one's model is Model, the
      --  other's is in Other; Right_Active says which side is active.
      Split          : Boolean := False;
      Right_Active   : Boolean := False;
      Other          : Pane_Holder;
   end record;

   --  Set only by the test suite (Files.Application.Windows.Testing): the
   --  window of this key (when nonzero) counts as not asked to close, though
   --  it has no native window to ask, so a test can hold one open beside
   --  windows that close. The application never sets it.
   Kept_Open_Key : Files.Application.Window_Key := 0;

   --  The setting's text size in this window's framebuffer pixels.
   function Scaled_Font_Size (Runtime : Runtime_Window) return Positive is
     (Files.Application.Window_Policy.Scaled_Font_Size
        (Runtime.Settings.Font_Pixel_Size, Runtime.Pixel_Ratio));

   package Runtime_Window_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Runtime_Window);

   --  The GLFW window reference of a desktop window.
   function As_Window
     (Handle : Window_Access)
      return Glfw.Windows.Window_Reference;

   --  A window's size in screen coordinates and its framebuffer's in
   --  pixels, read together: what a cursor position in the one is scaled to
   --  the other by.
   type Window_Geometry is record
      Window_W, Window_H : Glfw.Size := 0;
      Frame_W, Frame_H   : Glfw.Size := 0;
   end record;

   --  @param Runtime The window.
   --  @return Its sizes now; all zero without a native window.
   function Geometry_Of (Runtime : Runtime_Window) return Window_Geometry;

   --  Whether the window is still live: it has a native window, set up and
   --  not asked to close.
   --
   --  @param Runtime The window.
   --  @return True while it is live.
   function Is_Live (Runtime : Runtime_Window) return Boolean;

   --  Bring the window's current snapshot up to date with its model.
   --
   --  @param Runtime Window whose current snapshot is refreshed.
   procedure Refresh_Snapshot (Runtime : in out Runtime_Window);

   --  The snapshot slot to hit-test pointer input against.
   --
   --  @param Runtime Window asked about.
   --  @return The drawn slot, or the refreshed current one before any frame.
   function Hit_Slot (Runtime : in out Runtime_Window) return Snapshot_Slot;

   --  The layout of the frame pointer input is hit-tested against: that of
   --  Hit_Slot's snapshot, in unmirrored frame coordinates.
   --
   --  @param Runtime Window asked about.
   --  @param Geometry The window's and frame's sizes.
   --  @return The layout.
   function Hit_Layout
     (Runtime : in out Runtime_Window; Geometry : Window_Geometry) return Files.Rendering.Layout_Metrics;

   --  Run Step on every window in turn, as one window's step of the event
   --  loop: its items banded first (Controller.Sync_Grouping), the system
   --  clipboard written after (Flush_System_Clipboard), and its failure
   --  kept from the others -- noted, and its caches rebuilt next pass --
   --  before each other window takes the settings it may have changed.
   --
   --  @param Runtime_Windows Every open window.
   --  @param Step What each window runs.
   procedure For_Each_Window
     (Runtime_Windows : in out Runtime_Window_Vectors.Vector;
      Step            : not null access procedure (Runtime : in out Runtime_Window));

   --  A screen reader's request, and the window it is for.
   type Addressed_Request is record
      Window  : Files.Application.Window_Key;
      Request : A11y.Hosts.Request;
   end record;

   package Addressed_Request_Vectors is new Ada.Containers.Vectors (Positive, Addressed_Request);

   --  Answer the screen reader's requests, all taken from its queue first,
   --  each in its own window's step (For_Each_Window), in the order asked.
   --
   --  @param Runtime_Windows Every open window.
   --  @param Waiting The requests taken, each with its window.
   --  @param Perform How one request is carried out in its window.
   procedure Answer_Accessibility_Requests
     (Runtime_Windows : in out Runtime_Window_Vectors.Vector;
      Waiting         : Addressed_Request_Vectors.Vector;
      Perform         : not null access procedure
        (Runtime : in out Runtime_Window; Item : A11y.Hosts.Request));

   --  Set the zooms a screen reader asked for (Files.Application.Zoom_Ranges),
   --  each in its own window's step; one read in another view mode than the
   --  window shows now is left, as it was not this zoom that was read.
   --
   --  @param Runtime_Windows Every open window.
   procedure Answer_Zoom_Requests (Runtime_Windows : in out Runtime_Window_Vectors.Vector);

   --  Write the system-clipboard request the model recorded, if any: once
   --  after each window step (For_Each_Window), whatever input it ran.
   --
   --  @param Runtime Window whose request is written and cleared.
   procedure Flush_System_Clipboard (Runtime : in out Runtime_Window);

   --  Reveal the selection when a step since the last reveal set it by name.
   --
   --  @param Runtime Window whose selection may be scrolled into view.
   procedure Reveal_Pending_Selection (Runtime : in out Runtime_Window);

   --  Drain one window's queued key presses and typed text.
   procedure Handle_Keyboard
     (Runtime : in out Runtime_Window);

   --  Dispatch a click's (or a wheel's) input action to a window.
   procedure Dispatch_Click_Action
     (Runtime  : in out Runtime_Window;
      Action   : Files.Input_Actions.Input_Action;
      Modifiers : Guikit.Input.Modifier_Set);

   --  Where a pointer event lands in a window's frame, and what to hit-test
   --  it against: framebuffer coordinates, the frame's size and line
   --  height, and the snapshot slot drawn there (Hit_Slot). Inside is False
   --  for a cursor on or beyond the window's edge, or an empty frame: such a
   --  position names no pixel (Scale_Coordinate returns the framebuffer
   --  extent there), and the rest is then not set.
   type Hit_Position is record
      Inside      : Boolean := False;
      X           : Natural := 0;
      Y           : Natural := 0;
      Width       : Natural := 0;
      Height      : Natural := 0;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height;
      Slot        : Snapshot_Slot := Snapshot_Slot'First;
   end record;

   --  Where a cursor position lands in a window's frame.
   --
   --  @param Runtime Window hit; its snapshot is refreshed before any frame.
   --  @param Geometry The window's and its framebuffer's sizes.
   --  @param Cursor_X Cursor X in window coordinates.
   --  @param Cursor_Y Cursor Y in window coordinates.
   --  @return The position and what to hit-test it against.
   function Hit_Position_At
     (Runtime  : in out Runtime_Window;
      Geometry : Window_Geometry;
      Cursor_X : Glfw.Input.Mouse.Coordinate;
      Cursor_Y : Glfw.Input.Mouse.Coordinate)
      return Hit_Position;

   --  Where a point drawn at (X, Y) framebuffer pixels lands in the
   --  window's frame: an accessibility node's centre, as shown (reflected
   --  back in a mirrored layout, as a cursor's position is).
   --
   --  @param Runtime Window hit; its snapshot is refreshed before any frame.
   --  @param Geometry The window's and its framebuffer's sizes.
   --  @param X The point's X in framebuffer pixels, as shown.
   --  @param Y The point's Y in framebuffer pixels.
   --  @return The position and what to hit-test it against.
   function Frame_Hit_Position
     (Runtime  : in out Runtime_Window;
      Geometry : Window_Geometry;
      X, Y     : Natural)
      return Hit_Position;

   --  The input action a click at a position in the frame makes.
   --
   --  @param Runtime Window clicked.
   --  @param At_Point Where the click lands (Hit_Position_At,
   --    Frame_Hit_Position).
   --  @param Modifiers The modifiers held.
   --  @return The action, or none when nothing is there.
   function Click_Action_At
     (Runtime   : in out Runtime_Window;
      At_Point  : Hit_Position;
      Modifiers : Guikit.Input.Modifier_Set)
      return Files.Input_Actions.Input_Action;

   --  The input action a click at a cursor position makes.
   function Current_Click_Action
     (Runtime   : in out Runtime_Window;
      Geometry  : Window_Geometry;
      Cursor_X  : Glfw.Input.Mouse.Coordinate;
      Cursor_Y  : Glfw.Input.Mouse.Coordinate;
      Modifiers : Guikit.Input.Modifier_Set)
      return Files.Input_Actions.Input_Action;

   --  What the event loop carries from one pass to the next.
   type Event_Loop_State is record
      Recovery_Reported : Boolean := False;
      --  When the recovery report is next looked for. An addition, not
      --  Clock - Last: subtracting Time_First overflows, and that raised on
      --  every pass of the loop, which then never drew another frame.
      Next_Recovery_Check : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
      --  Whether the settings open in a window of their own
      --  (Host_Settings_Window): so in a desktop run; a caller driving the
      --  pass itself keeps the pane in the window it was opened in.
      Settings_In_Window  : Boolean := False;
      --  The recent list and the saved searches the program's icon was last
      --  offered for (Offer_App_Tasks), and whether it was offered at all.
      App_Tasks_Offered   : Boolean := False;
      Offered_Recent      : Files.Types.String_Vectors.Vector;
      Offered_Searches    : Files.Types.String_Vectors.Vector;
      --  The folder the desktop's own record was last told (Place_History).
      Noted_Place         : Ada.Strings.Unbounded.Unbounded_String;
      --  When freed memory was last given back to the host (Return_Memory);
      --  until it first was, when the loop started, once Memory_Timed.
      Memory_Timed        : Boolean := False;
      Memory_Returned     : Boolean := False;
      Memory_Since        : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
   end record;

   --  One pass of the event loop after its wait: screen-reader requests,
   --  input, settings sharing, rendering, watching and folder sizes for every
   --  window. Run and the live smoke both drive the windows through this, so
   --  the smoke runs the loop the program runs. A failure is counted
   --  (Files.Diagnostics.Note_Event_Loop) and the pass skipped.
   --
   --  @param Runtime_Windows The open windows.
   --  @param State Carried from the previous pass.
   procedure Event_Loop_Pass
     (Runtime_Windows : in out Runtime_Window_Vectors.Vector;
      State           : in out Event_Loop_State);

   --  Carry out a screen reader's request on a window.
   procedure Perform_Accessibility_Request
     (Runtime : in out Runtime_Window;
      Item    : A11y.Hosts.Request);

   --  Apply one window's pending mouse input.
   procedure Handle_Mouse
     (Runtime : in out Runtime_Window);

   --  The wait while a background paste runs (see Event_Loop_Wait).
   Paste_Wait_Timeout : constant Duration := 0.001;

   --  The wait while a film is played: its pictures are to be shown in time.
   Film_Wait_Timeout : constant Duration := 0.005;

   --  How long the event loop may wait for input: Paste_Wait_Timeout while
   --  any window carries out a paste through a helper process, else
   --  Event_Wait_Timeout, cut short to when a held-back mouse release
   --  (Guikit.Input.Mouse_Buttons.Ready_At) may be handled. Files.Application.Window_Policy
   --  decides each window's part.
   function Event_Loop_Wait (Runtime_Windows : Runtime_Window_Vectors.Vector) return Duration;

   --  Release every window and its resources, every one marked closing
   --  first: what one's closing write took in, the windows after it only
   --  take (Share_Settings_From), starting no work.
   procedure Release_All (Runtime_Windows : in out Runtime_Window_Vectors.Vector);

   --  Release every window asked to close, all of them marked closing
   --  first, each handing what its closing write took in to the windows
   --  left (Share_Settings_From), and drop it from Runtime_Windows.
   procedure Release_Closed_Windows (Runtime_Windows : in out Runtime_Window_Vectors.Vector);

   --  End one window: through Controller.End_Window when it was opened
   --  (its jobs, history, and one closing write -- what a held key or a
   --  column drag still under way put in force), its watch, background
   --  readers and native window.
   procedure Release_Window (Runtime : in out Runtime_Window);

   --  Hand the settings window Index changed since the last sync to every
   --  other window from From on; a window closing only takes them.
   --
   --  @param Runtime_Windows Every window.
   --  @param Index The window whose settings may have changed.
   --  @param From The first window to take them.
   procedure Share_Settings_From
     (Runtime_Windows : in out Runtime_Window_Vectors.Vector;
      Index           : Positive;
      From            : Positive := Positive'First);

   --  Open a native window for a startup window and append it.
   procedure Append_Runtime_Window
     (Runtime_Windows : in out Runtime_Window_Vectors.Vector;
      Startup_Window  : Files.Application.Startup_Window;
      Settings        : Files.Settings.Settings_Model;
      Settings_Path   : Ada.Strings.Unbounded.Unbounded_String;
      Width           : Natural;
      Height          : Natural);

   --  Render one window's frame.
   procedure Render_Window
     (Runtime : in out Runtime_Window);

   --  Whether any window has rendered a frame.
   function Any_Runtime_Frame_Rendered
     (Runtime_Windows : Runtime_Window_Vectors.Vector)
      return Boolean;

end Files.Application.Windows;
