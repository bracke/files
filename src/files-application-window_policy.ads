with Files.Input_Actions;
with Ada.Real_Time;

with Files.UI_Types;
with Glfw;
with Glfw.Input.Mouse;
with Guikit.Display_Scale;
with Guikit.Input;
with Guikit.Settings_Panel;

--  The window layer's decisions that need no window: what the host offers a
--  desktop run, which held keys repeat, what typed characters and wheel
--  steps become, where a pointer lands in the frame (scaled to framebuffer
--  pixels, reflected in a mirrored layout), when two presses are a double
--  click and when a press waits for its release, when a press becomes a drag, how
--  many framebuffer pixels a window pixel is, the text size that gives, what
--  an assistive technology's request does, when a wheel zoom is saved, and
--  how long the event loop may sleep waiting for input (Fold, from what each
--  window has pending; Files.Application.Windows.Event_Loop_Wait only
--  gathers it).
--  Files.Application.Windows applies them to GLFW and Vulkan; here they are
--  unit-tested.
package Files.Application.Window_Policy is

   --  What this host offers a desktop run, found without opening a window.
   type Desktop_Capabilities is record
      Display_Available       : Boolean := False;
      Vulkan_Available        : Boolean := False;
      Live_Window_Smoke_Ready : Boolean := False;
   end record;

   --  The capabilities a host with this display and this Vulkan has: a live
   --  window smoke needs both.
   --
   --  @param Display Whether a window can be shown.
   --  @param Vulkan Whether Vulkan is usable.
   --  @return The capability flags.
   function Capabilities_Of (Display, Vulkan : Boolean) return Desktop_Capabilities is
     (Display_Available => Display, Vulkan_Available => Vulkan, Live_Window_Smoke_Ready => Display and then Vulkan);

   --  Accumulate a fractional scroll offset into whole scroll lines.
   --
   --  @param Remainder Fractional offset carried from previous callbacks.
   --  @param Offset New GLFW-style scroll offset to add.
   --  @return Whole scroll lines produced by the accumulated offset.
   function Accumulate_Scroll_Offset
     (Remainder : in out Long_Float;
      Offset    : Long_Float)
      return Integer;

   --  Add pending scroll line counts using saturation.
   --
   --  @param Current Pending scroll lines already queued.
   --  @param Change Newly accumulated scroll lines.
   --  @return Saturated sum of current and new scroll lines.
   function Add_Pending_Scroll
     (Current : Integer;
      Change  : Integer)
      return Integer;

   --  Encode a GLFW character callback value for the byte-oriented text controller.
   --
   --  Control characters and invalid Unicode scalar values are ignored.
   --
   --  @param Char Character callback value reported by GLFW.
   --  @return UTF-8 bytes to append to focused text input, or an empty string.
   function Text_Input_Bytes
     (Char : Wide_Wide_Character)
      return String;

   --  Scale a window-relative mouse coordinate into framebuffer coordinates.
   --
   --  @param Value Mouse coordinate in the source window dimension.
   --  @param Source Source window dimension.
   --  @param Target Target framebuffer dimension.
   --  @return Clamped target coordinate, or zero for invalid dimensions.
   function Scale_Coordinate
     (Value  : Glfw.Input.Mouse.Coordinate;
      Source : Glfw.Size;
      Target : Glfw.Size)
      return Natural;

   --  Where a point drawn at X framebuffer pixels lands in the frame's own
   --  coordinates: X, reflected in a mirrored layout as a cursor's position
   --  is (Scale_X).
   --
   --  @param X The point's X as shown.
   --  @param Frame_Width The framebuffer's width.
   --  @return The X the frame is hit-tested at.
   function Frame_X (X, Frame_Width : Natural) return Natural;

   --  Scale_Coordinate for the pointer's X, reflected in a right-to-left
   --  (mirrored) layout so it names the column of the frame as drawn before
   --  mirroring, where layouts and hit tests work. A pointer past the right
   --  edge of a mirrored window (a drag held outside it) is past the drawn
   --  frame's left edge, column 0, as Guikit.Mirroring.Mirror_X maps it; a
   --  click there never reaches a hit test, which Cursor_Is_Inside_Window
   --  gates.
   --
   --  @param Value Mouse X in the source window width.
   --  @param Source Window width.
   --  @param Target Framebuffer width.
   --  @return The column hit tests use.
   function Scale_X
     (Value  : Glfw.Input.Mouse.Coordinate;
      Source : Glfw.Size;
      Target : Glfw.Size)
      return Natural;

   --  Convert a scrollbar thumb position into its logical scroll offset.
   --
   --  Thumb_Top is relative to the beginning of the track. Positions beyond
   --  the usable thumb travel are clamped, so the bottom of the track maps to
   --  Maximum exactly even when the content's final page is partial.
   --
   --  @param Thumb_Top Relative top of the dragged thumb.
   --  @param Track_Length Total scrollbar track length.
   --  @param Thumb_Length Length of the draggable thumb.
   --  @param Maximum Largest valid logical scroll offset.
   --  @return Proportional logical offset in the range 0 .. Maximum.
   function Scrollbar_Drag_Offset
     (Thumb_Top    : Natural;
      Track_Length : Natural;
      Thumb_Length : Natural;
      Maximum      : Natural)
      return Natural;

   --  Whether a scrollbar drag goes on while an overlay is on top: only one of
   --  the overlay's own region, a preview's bars or the folder pick's tree.
   --  A drag of what the overlay covers ends as it opens.
   --
   --  @param Target The region dragged.
   --  @param Top The overlay on top.
   --  @return True when Target is Top's.
   function Keeps_Scrollbar_Drag
     (Target : Files.Input_Actions.Scroll_Target;
      Top    : Files.UI_Types.Input_Overlay)
      return Boolean;

   --  Return whether raw GLFW cursor coordinates name a pixel inside a window.
   --  Test this before scaling: Scale_Coordinate clamps negative values to zero,
   --  which intentionally loses the distinction between outside-left/top and
   --  the first pixel.
   --
   --  @param X Raw horizontal cursor coordinate.
   --  @param Y Raw vertical cursor coordinate.
   --  @param Width Window width in screen coordinates.
   --  @param Height Window height in screen coordinates.
   --  @return True when the coordinate lies inside the half-open window bounds.
   function Cursor_Is_Inside_Window
     (X      : Glfw.Input.Mouse.Coordinate;
      Y      : Glfw.Input.Mouse.Coordinate;
      Width  : Glfw.Size;
      Height : Glfw.Size)
      return Boolean;

   --  Whether the pointer has travelled far enough from its press for a drag.
   --
   --  @param Delta_X Horizontal travel, in the pointer's pixels.
   --  @param Delta_Y Vertical travel, in the pointer's pixels.
   --  @param Scale The pointer's pixels per drawn pixel: the display's
   --    scale (Display_Scale) for framebuffer coordinates, Window_Drag_Scale
   --    for window coordinates.
   --  @return True once either travel reaches Drag_Distance drawn pixels.
   function Is_Drag (Delta_X, Delta_Y : Long_Float; Scale : Float) return Boolean;

   --  Window pixels per drawn pixel, for Is_Drag over window coordinates:
   --  the display's scale less what the framebuffer already has over the
   --  window (1.0 on a Retina display, whose window pixels are drawn
   --  pixels; 1.5 on a display at 150%, whose window pixels are the
   --  framebuffer's).
   --
   --  @param Frame_Width The framebuffer's width.
   --  @param Window_Width The window's width.
   --  @param Scale The display's scale (Display_Scale).
   --  @return The scale; Scale itself while either width is unknown (0).
   function Window_Drag_Scale (Frame_Width, Window_Width : Natural; Scale : Float) return Float is
     (if Frame_Width = 0 or else Window_Width = 0 then Scale
      else Scale * Float (Window_Width) / Float (Frame_Width));

   --  Whether a held key repeats: only keys that move, delete or zoom do; a
   --  held Enter opens once, a held Space previews once.
   --
   --  @param Key The key, resolved through the keyboard layout.
   --  @return True when its system repeat is acted on.
   function Key_Repeats (Key : Guikit.Input.Key_Code) return Boolean is
     (Key in Guikit.Input.Key_Left | Guikit.Input.Key_Right | Guikit.Input.Key_Up | Guikit.Input.Key_Down
           | Guikit.Input.Key_Page_Up | Guikit.Input.Key_Page_Down
           | Guikit.Input.Key_Backspace | Guikit.Input.Key_Delete
           | Guikit.Input.Key_Equal | Guikit.Input.Key_Minus);

   --  Whether a held key's repeated character is typing although the key
   --  itself does not repeat: in a text field (rename, filter, path, the
   --  palette's query, a settings or ownership field) a held letter or
   --  space types on, as everywhere else; over the grid it would only redo
   --  a type-ahead or a preview, so it is dropped.
   --
   --  @param Focus What has the keyboard.
   --  @return True when a repeat's character is typed.
   function Held_Key_Types (Focus : Files.UI_Types.Focus_Target) return Boolean is
     (Files.UI_Types."/=" (Focus, Files.UI_Types.Focus_None));

   --  The scale to draw at, from the framebuffer's size and the content
   --  scale (Guikit.Display_Scale, shared with the launcher).
   --
   --  @param Frame_Width The framebuffer's width.
   --  @param Window_Width The window's width.
   --  @param Content_Scale The window's content scale (1.0 for none).
   --  @param Current The scale in use, kept while either width is unknown (0).
   --  @return The scale to draw at, from 1 to 8.
   function Display_Scale
     (Frame_Width, Window_Width : Natural;
      Content_Scale             : Float;
      Current                   : Float) return Float
     renames Guikit.Display_Scale.Display_Scale;

   --  A text size setting in framebuffer pixels.
   --
   --  @param Size The setting, in window pixels.
   --  @param Ratio Display_Scale.
   --  @return The pixel size glyphs are made at.
   function Scaled_Font_Size (Size : Positive; Ratio : Float) return Positive
     renames Guikit.Display_Scale.Scaled;

   --  What an assistive technology's request does, given the click its
   --  node's centre would be: Activate opens an item (a double-click; Select
   --  and Focus only select it), and a column header sorts by its column
   --  rather than arming a drag no pointer will finish. The zoom slider does
   --  nothing: its centre is no zoom asked for, a value set is
   --  (Files.Application.Zoom_Ranges).
   --
   --  @param Click The click at the node's centre.
   --  @param Activate True for an Activate request.
   --  @return The action to dispatch.
   function Accessibility_Action
     (Click    : Files.Input_Actions.Input_Action;
      Activate : Boolean)
      return Files.Input_Actions.Input_Action;

   --  The text field a screen reader's request for a node names
   --  (Files.Events.Translate_Field_Request), with the node's box as shown,
   --  reflected back first in a mirrored layout.
   --
   --  @param X The node's left edge as shown, in framebuffer pixels.
   --  @param Y The node's top edge.
   --  @param Width The node's width.
   --  @param Height The node's height.
   --  @param Frame_Width The frame's width.
   --  @param Toolbar_Top The toolbar's top (Files.Rendering.Layouts.Toolbar_Y).
   --  @param Line_Height Row height in pixels.
   --  @return Focusing that field, or no action for any other node.
   function Field_Request
     (X, Y, Width, Height : Natural;
      Frame_Width         : Natural;
      Toolbar_Top         : Natural;
      Line_Height         : Positive)
      return Files.Input_Actions.Input_Action;

   --  Whether an Activate request also presses Space: on a focused settings
   --  toggle or choice, which a click on its row's middle only focuses.
   --
   --  @param Activate True for an Activate request.
   --  @param Focus Where the window's keyboard focus is.
   --  @param Field The focused settings field's kind.
   --  @return True when Space should follow.
   function Activation_Presses_Space
     (Activate : Boolean;
      Focus    : Files.UI_Types.Focus_Target;
      Field    : Guikit.Settings_Panel.Field_Kind)
      return Boolean;

   --  How long the wheel or a held key must rest before what it put in
   --  force is saved: long enough to cover a pinch or a fast spin.
   Held_Save_Delay : constant Ada.Real_Time.Time_Span := Ada.Real_Time.Milliseconds (500);

   --  How long a key still held may go without repeating before what its
   --  repeats put in force is saved anyway: long enough for a system's
   --  slowest key repeat to arrive again (a release the window missed).
   Held_Settings_Timeout : constant Ada.Real_Time.Time_Span := Ada.Real_Time.Milliseconds (1_000);

   --  Whether a deferred settings save (a wheel zoom, a held zoom chord or
   --  a held settings step, Model.Defer_Held_Save) is written now: one
   --  durable write per gesture, not one per wheel step or key repeat.
   --
   --  @param Deferred True while a save is deferred.
   --  @param Force True when it must be written at once (another input
   --    comes first, a window closing).
   --  @param Repeating True while a key is held repeating.
   --  @param Now The current time.
   --  @param Held_At When the wheel or a held key last moved a setting.
   --  @return True when the settings should be written.
   function Held_Save_Due
     (Deferred  : Boolean;
      Force     : Boolean;
      Repeating : Boolean;
      Now       : Ada.Real_Time.Time;
      Held_At   : Ada.Real_Time.Time)
      return Boolean;

   --  How long after the start the memory it freed is given back to the
   --  host, and how long is left between giving it back after that: a window
   --  in use keeps what it is about to need again (Memory_Return_Due).
   Memory_Settle_Delay    : constant Ada.Real_Time.Time_Span := Ada.Real_Time.Seconds (5);
   Memory_Return_Interval : constant Ada.Real_Time.Time_Span := Ada.Real_Time.Seconds (30);

   --  Whether the memory freed at the start, or by the windows' work since,
   --  is given back to the host now. The C allocator keeps it otherwise:
   --  after a start it held some 35 MB that nothing used. It waits for no
   --  pause in the drawing, as a sampled figure in the bottom bar may never
   --  leave one, and giving memory back takes a fraction of a millisecond.
   --
   --  @param Now The current time.
   --  @param Shown_At When a window last showed a new picture.
   --  @param Since When memory was last given back; before the first time,
   --    when the event loop started.
   --  @param First Whether it was never given back yet.
   --  @return True after the start, then only when a window worked since.
   function Memory_Return_Due
     (Now      : Ada.Real_Time.Time;
      Shown_At : Ada.Real_Time.Time;
      Since    : Ada.Real_Time.Time;
      First    : Boolean)
      return Boolean;

   --  How long a pause in typing ends the type-ahead prefix, so the next
   --  letter starts a fresh one.
   Type_Ahead_Timeout : constant Ada.Real_Time.Time_Span := Ada.Real_Time.Seconds (1);

   --  Whether a pending type-ahead prefix has expired.
   --
   --  @param Pending True while a type-ahead prefix is being typed.
   --  @param Now The current time.
   --  @param Typed_At When the prefix last grew.
   --  @return True when the prefix should be dropped
   --    (Controller.Expire_Type_Ahead).
   function Type_Ahead_Expired
     (Pending  : Boolean;
      Now      : Ada.Real_Time.Time;
      Typed_At : Ada.Real_Time.Time)
      return Boolean;

   --  The dragged item's visible index now. The index taken at the press
   --  stands while the rows are those it was taken from; once they moved (a
   --  watched refresh reordering the list mid-drag) it would name another
   --  item, so the item is found again by its path, and an item gone since
   --  ends the drag (0).
   --
   --  @param Index The visible index the drag knows, 0 for no drag.
   --  @param Index_Rows The rows revision Index was taken at.
   --  @param Rows The model's rows revision now.
   --  @param Path The dragged item's full path.
   --  @param Index_Of The visible index of an item by its path, 0 if none.
   --  @return The dragged item's visible index, or 0.
   function Drag_Source_Now
     (Index      : Natural;
      Index_Rows : Natural;
      Rows       : Natural;
      Path       : String;
      Index_Of   : not null access function (Path : String) return Natural)
      return Natural is
     (if Index = 0 or else Index_Rows = Rows then Index else Index_Of (Path));

   --  What one window has pending that may cut the wait short.
   type Window_Pending is record
      --  A paste carried out through a helper process is under way: its
      --  progress is polled, not posted as an event.
      Background_Paste : Boolean := False;
      --  When the oldest queued mouse change may be handled
      --  (Guikit.Input.Mouse_Buttons.Ready_At): the end of the debounce window of
      --  a held-back left release, Time_Last for an empty queue.
      Mouse_Ready : Ada.Real_Time.Time := Ada.Real_Time.Time_Last;
   end record;

   --  What every open window has pending, one entry a window.
   type Pending_List is array (Positive range <>) of Window_Pending;

   --  The wait all windows allow: Window_Wait folded over Windows, each
   --  window's answer the next one's limit, so the shortest wins.
   --
   --  @param Now The current time.
   --  @param Windows What each open window has pending.
   --  @param Limit The loop's normal wait; the answer with no window, or
   --    none with anything pending.
   --  @param Prompt The short wait for work that is due now.
   --  @return The shortest wait any window allows, at most Limit, never
   --    negative.
   function Fold
     (Now     : Ada.Real_Time.Time;
      Windows : Pending_List;
      Limit   : Duration;
      Prompt  : Duration)
      return Duration;

   --  Whether a left press on a listed item activates it: the second click
   --  of a double click lands on the same row (Item_Index, 1-based) of the
   --  same file (Path) as the click before, within Interval of it. A row of
   --  a listing reordered in between, or of the folder the first click
   --  opened, is another file.
   --
   --  @param Item_Index The row pressed.
   --  @param Path The file the row shows.
   --  @param Last_Item The row the click before landed on; 0 for none.
   --  @param Last_Path The file it showed.
   --  @param Now When this press went down.
   --  @param Last_Time When the click before went down.
   --  @param Interval The longest a double click may take.
   --  @return True for the second click of a double click.
   function Is_Double_Click
     (Item_Index : Positive;
      Path       : String;
      Last_Item  : Natural;
      Last_Path  : String;
      Now        : Ada.Real_Time.Time;
      Last_Time  : Ada.Real_Time.Time;
      Interval   : Ada.Real_Time.Time_Span)
      return Boolean;

   --  Which click in a row a press on a preview's text is: the first puts a
   --  place there, the second selects its word, the third its line, a fourth
   --  begins again.
   --
   --  @param Last The click before was so many in a row; 0 for none.
   --  @param Soon Whether it was as short a time ago as a double click takes.
   --  @param Near Whether it was on the same spot, give or take a drag's
   --    first pixels.
   --  @return 1 to 3.
   function Click_In_Row (Last : Natural; Soon : Boolean; Near : Boolean) return Positive is
     (if Soon and then Near and then Last in 1 .. 2 then Last + 1 else 1);

   --  Whether a left press on a listed item is held back until the button
   --  is released: a press on part of a selection of several, or with Ctrl
   --  on a selected item, may start dragging all of it, so only a release
   --  without a drag selects just this item (or, with Ctrl, toggles it). A
   --  Shift press extends the range at once.
   --
   --  @param Item_Selected Whether the pressed item is selected.
   --  @param Selected_Count How many items are selected.
   --  @param Modifiers The modifiers held at the press.
   --  @return True when the click waits for the release.
   function Defers_Click
     (Item_Selected  : Boolean;
      Selected_Count : Natural;
      Modifiers      : Guikit.Input.Modifier_Set)
      return Boolean;

   --  Whether releasing a press on empty main-view space clears the
   --  selection: a plain click does; a rectangle drag selects instead, and
   --  Ctrl or Shift (Additive) keep the selection.
   --
   --  @param Moved The press was dragged past the threshold.
   --  @param Additive Ctrl or Shift was held at the press.
   --  @return True when the release clears the selection.
   function Empty_Click_Clears (Moved, Additive : Boolean) return Boolean
   is (not Moved and then not Additive);

   --  What releasing a pressed details header cell does: a press dragged past
   --  the threshold moves the column where it is dropped; one that never was
   --  is a click, which sorts by the column (when it sorts, and the release
   --  is still on the pressed cell, which the caller checks); a release
   --  outside the window does neither.
   type Header_Release is (Header_Does_Nothing, Header_Moves_Column, Header_Sorts);

   --  What releasing a pressed details header cell does.
   --
   --  @param Inside Whether the release is inside the window.
   --  @param Dragged Whether the press passed the drag threshold.
   --  @param Sorts Whether the pressed column has a sort command.
   --  @return What the release does.
   function Header_Release_Of (Inside, Dragged, Sorts : Boolean) return Header_Release is
     (if not Inside then Header_Does_Nothing
      elsif Dragged then Header_Moves_Column
      elsif Sorts then Header_Sorts
      else Header_Does_Nothing);

   --  What a left press does: open the item (the second click of a double
   --  click, Is_Double_Click), wait for the release (Defers_Click), or act
   --  at once -- anything that is no listed item acts at once.
   type Press_Outcome is (Press_Activates, Press_Waits, Press_Acts);

   --  What a left press does.
   --
   --  @param Is_Item Whether it went down on a listed item.
   --  @param Double Whether it is the second click of a double click.
   --  @param Item_Selected Whether the pressed item is selected.
   --  @param Selected_Count How many items are selected.
   --  @param Modifiers The modifiers held at the press.
   --  @return What the press does.
   function Press_Kind
     (Is_Item        : Boolean;
      Double         : Boolean;
      Item_Selected  : Boolean;
      Selected_Count : Natural;
      Modifiers      : Guikit.Input.Modifier_Set)
      return Press_Outcome is
     (if not Is_Item then Press_Acts
      elsif Double then Press_Activates
      elsif Defers_Click (Item_Selected, Selected_Count, Modifiers) then Press_Waits
      else Press_Acts);

   --  What a left release does: drop what was dragged on the item it ended
   --  over (not on the item it started from), and act on the click a press
   --  held back (Press_Waits) when there was no drag and its item is still
   --  listed.
   type Release_Outcome is record
      --  The item the dragged items are dropped on; 0 for no drop.
      Drop_On     : Natural := 0;
      --  Where the held-back click's item is listed now; 0 for no click.
      Deferred_At : Natural := 0;
   end record;

   --  What a left release does.
   --
   --  @param Dragged Whether the pointer dragged since the press.
   --  @param Source_Index The item the drag started from; 0 for none.
   --  @param Over_Item Whether the release is over a listed item.
   --  @param Over_Index That item.
   --  @param Deferred_Pending Whether the press held its click back.
   --  @param Deferred_Index Where the held-back click's item is listed now;
   --    0 when it is gone.
   --  @return The drop and the click the release makes.
   function Release_Of
     (Dragged          : Boolean;
      Source_Index     : Natural;
      Over_Item        : Boolean;
      Over_Index       : Natural;
      Deferred_Pending : Boolean;
      Deferred_Index   : Natural)
      return Release_Outcome is
     ((Drop_On     =>
         (if Dragged and then Source_Index /= 0 and then Over_Item and then Over_Index /= Source_Index
          then Over_Index else 0),
       Deferred_At => (if Deferred_Pending and then not Dragged then Deferred_Index else 0)));

private

   --  How far, in drawn pixels (the frame's pixels divided by the display's
   --  scale, Display_Scale), the pointer travels with the button down
   --  before a press becomes a drag: a file drag, a column reorder or a
   --  marquee alike. Below it the press is a click. Counted in drawn
   --  pixels, it is as far for the hand as the interface is large: the same
   --  on a 2x Retina display, a Windows or X11 display at 150% and a 1x one.
   Drag_Distance : constant := 5;

   function Is_Drag (Delta_X, Delta_Y : Long_Float; Scale : Float) return Boolean is
     (abs Delta_X >= Long_Float (Drag_Distance) * Long_Float (Scale)
      or else abs Delta_Y >= Long_Float (Drag_Distance) * Long_Float (Scale));

   --  The wait one window allows.
   --
   --  @param Now The current time.
   --  @param Pending What the window has pending.
   --  @param Limit The wait allowed so far; the longest answer.
   --  @param Prompt The short wait for work that is due now: a running
   --    background paste, or a mouse change whose time has come.
   --  @return Limit, cut to Prompt while a background paste runs or when the
   --    mouse change is already due, and to the time left until it becomes
   --    due otherwise. Never more than Limit, never negative, never raises,
   --    wherever in the clock's range Now and Mouse_Ready lie.
   function Window_Wait
     (Now     : Ada.Real_Time.Time;
      Pending : Window_Pending;
      Limit   : Duration;
      Prompt  : Duration)
      return Duration;

   --  The X of a screen reader's node box in the frame as drawn before
   --  mirroring: the tree a screen reader is given is the shown one, which a
   --  right-to-left (mirrored) layout reflects, while layouts and hit tests
   --  work unmirrored. A box reaching past the frame stays where it is.
   --
   --  @param X The box's left edge as shown.
   --  @param Width The box's width.
   --  @param Frame_Width The frame's width.
   --  @return The box's left edge as drawn.
   function Unmirrored_Node_X (X, Width, Frame_Width : Natural) return Natural;

end Files.Application.Window_Policy;
