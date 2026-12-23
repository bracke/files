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

   --  Where a dragged tab would go if let go at a point.
   type Tab_Drop is record
      --  The place it moves to, counted from 1; 0 for none.
      Target : Natural := 0;
      --  It goes into a window of its own.
      Window : Boolean := False;
   end record;

   --  Where the From-th tab, dragged, goes if let go at Cursor_X, Cursor_Y
   --  (window coordinates): onto another tab, there; along the bar past the
   --  last tab, last; well below the bar or off the window, into a window
   --  of its own. Nothing with one tab.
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
