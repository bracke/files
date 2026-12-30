with Files.Rendering.Layouts.Tabs;
with Files.Input_Actions;
--  The pointer gestures the window layer tracks across frames: a scrollbar
--  drag, a details column resize or reorder, a marquee (rubber-band)
--  selection, and a tab dragged along the tab bar. Each is armed by its begin action and then updated once per
--  frame from the cursor and the left button, outside the model, until the
--  button is released or an overlay takes the input.
private package Files.Application.Windows.Gestures is

   --  Arm the gesture a begin action starts.
   --
   --  @param Runtime Window whose gesture state is armed.
   --  @param Action The click's input action.
   --  @param Armed True when Action began a gesture, which then needs no
   --  further dispatch; False leaves Runtime unchanged.
   procedure Arm
     (Runtime : in out Runtime_Window;
      Action  : Files.Input_Actions.Input_Action;
      Armed   : out Boolean);

   --  Set the zoom the window's bottom bar shows. The icons' is in force now
   --  and saved once it rests, as the wheel's is; a preview's is its
   --  window's alone.
   --
   --  @param Runtime The window.
   --  @param Percent The zoom, held to the slider's limits.
   --  @param Snap Whether an image snaps to its own size close to it.
   procedure Set_Shown_Zoom (Runtime : in out Runtime_Window; Percent : Positive; Snap : Boolean);

   --  Where a dragged tab would go if let go at a point.
   type Tab_Drop is record
      --  The place it moves to, counted from 1; 0 for none.
      Target : Natural := 0;
      --  It goes into a window of its own.
      Window : Boolean := False;
   end record;

   --  Where the pointer is, in window coordinates.
   --
   --  @param Runtime An open window.
   --  @param X Its X; outside the window's width when it is beside it.
   --  @param Y Its Y.
   procedure Read_Cursor (Runtime : Runtime_Window; X, Y : out Glfw.Input.Mouse.Coordinate);

   --  What of the tab bar a point is on, as the bar is drawn.
   --
   --  @param Runtime The window.
   --  @param Geometry The window's and frame's sizes.
   --  @param X Point in frame pixels, unmirrored.
   --  @param Y Point in frame pixels.
   --  @return The part under it; No_Part with one tab (no bar).
   function Tab_Bar_Hit
     (Runtime  : in out Runtime_Window;
      Geometry : Window_Geometry;
      X, Y     : Natural)
      return Files.Rendering.Layouts.Tabs.Tab_Hit;

   --  Carry out a press on the tab bar, or a screen reader's on a node of
   --  it: a tab is shown, its close button closes it, the New Tab button
   --  opens one, a button at the end scrolls the bar. The window layer
   --  shows and closes tabs on its next pass (Host_Tabs).
   --
   --  @param Runtime The window.
   --  @param Hit What was pressed.
   procedure Press_Tab_Bar
     (Runtime : in out Runtime_Window;
      Hit     : Files.Rendering.Layouts.Tabs.Tab_Hit);

   --  Scroll the tab bar, when its tabs do not all fit.
   --
   --  @param Runtime The window.
   --  @param By How many tabs, negative towards the first.
   procedure Scroll_Tab_Bar (Runtime : in out Runtime_Window; By : Integer);

   --  Where the From-th tab, dragged, goes if let go at Cursor_X, Cursor_Y
   --  (window coordinates): onto another tab, there; along the bar past the
   --  last tab, last; below the toolbar or off the window, into a window
   --  of its own. The only tab goes nowhere but off the window: into another
   --  (Host_Tabs).
   --
   --  @param Runtime The window.
   --  @param From The tab dragged.
   --  @param Cursor_X Pointer X in window coordinates.
   --  @param Cursor_Y Pointer Y in window coordinates.
   --  @param Geometry The window's and frame's sizes.
   --  @return Where it goes.
   function Tab_Drop_At
     (Runtime  : in out Runtime_Window;
      From     : Positive;
      Cursor_X : Glfw.Input.Mouse.Coordinate;
      Cursor_Y : Glfw.Input.Mouse.Coordinate;
      Geometry : Window_Geometry)
      return Tab_Drop;

   --  Where another window's tab, let go here, comes in: over a tab, before
   --  or after it by the half it is over; elsewhere on the tab bar or the
   --  toolbar, last.
   --
   --  @param Runtime The window it is dragged over.
   --  @param X Pointer X in window units from the active pane's left edge.
   --  @param Y Pointer Y in its window coordinates.
   --  @return Its place, counted from 1; 0 below the toolbar, over the pane
   --    not in use, or while an overlay is open: it does not come in there.
   function Join_Place (Runtime : in out Runtime_Window; X, Y : Glfw.Input.Mouse.Coordinate) return Natural;

   --  Advance every armed gesture by one frame, after cancelling them all
   --  while an input-owning overlay is open.
   --
   --  @param Runtime Window whose gestures move.
   --  @param Cursor_X Cursor X in window coordinates.
   --  @param Cursor_Y Cursor Y in window coordinates.
   --  @param Geometry The window's and its framebuffer's sizes.
   --  @param Mouse_Down Whether the left button is held.
   procedure Update
     (Runtime    : in out Runtime_Window;
      Cursor_X   : Glfw.Input.Mouse.Coordinate;
      Cursor_Y   : Glfw.Input.Mouse.Coordinate;
      Geometry   : Window_Geometry;
      Mouse_Down : Boolean);

end Files.Application.Windows.Gestures;
