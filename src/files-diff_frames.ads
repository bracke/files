with Ada.Strings.Unbounded;

with Guikit.Diff_View;
with Guikit.Draw;

with Files.Diffing;

--  What the diff window shows and what its input does, without a window:
--  a bar of buttons, the two files' names, the two texts side by side
--  (Guikit.Diff_View) and a status line. Files.Application.Diff_Window
--  draws the frames built here and hands its keys and clicks over.
package Files.Diff_Frames is

   --  The bar's buttons, in the order drawn.
   type Button is (Previous_Button, Next_Button, Undo_Button, Save_Button, Whitespace_Button);

   type Side_Flags is array (Files.Diffing.Side) of Boolean;

   type Side_Texts is array (Files.Diffing.Side) of Ada.Strings.Unbounded.Unbounded_String;

   --  One comparison on screen: the two files, their comparison, where the
   --  view is scrolled to, the change the view is at (0 for none), the
   --  status line's message, and Problem: why there is nothing to compare,
   --  shown in place of the texts. Armed: a close was asked for with
   --  unsaved changes, and the next one discards them. Revisions: the files
   --  as last read or saved (Files.Diffing.Revision_Of). Overwrite: the
   --  sides whose file a save said another program changed, which the next
   --  save writes over. Dragging: the scrollbar's thumb is held, Drag_Grip
   --  pixels below its top.
   type State is record
      Paths          : Side_Texts;
      Doc            : Files.Diffing.Document;
      Scroll         : Natural := 0;
      Column_Scroll  : Natural := 0;
      Current_Change : Natural := 0;
      Message        : Ada.Strings.Unbounded.Unbounded_String;
      Message_Failed : Boolean := False;
      Problem        : Ada.Strings.Unbounded.Unbounded_String;
      Armed          : Boolean := False;
      Revisions      : Side_Texts;
      Overwrite      : Side_Flags := [others => False];
      Dragging       : Boolean := False;
      Drag_Grip      : Natural := 0;
   end record;

   type Box is record
      X, Y, Width, Height : Natural := 0;
   end record;

   type Button_Boxes is array (Button) of Box;

   --  Where a frame's parts are, in pixels.
   type Frame_Layout is record
      Width       : Natural := 0;
      Height      : Natural := 0;
      Line_Height : Positive := 20;
      Bar_Height  : Natural := 0;
      Buttons     : Button_Boxes;
      Names_Y     : Natural := 0;
      View        : Guikit.Diff_View.View_Layout;
      Status_Y    : Natural := 0;
   end record;

   --  Read the two files and compare them. A file that cannot be compared
   --  leaves Problem saying why.
   --
   --  @param Left The left file's path.
   --  @param Right The right file's path.
   --  @return The comparison, at its first change.
   function Open (Left : String; Right : String) return State;

   --  @param View A comparison.
   --  @param Width The frame's width in pixels.
   --  @param Height The frame's height in pixels.
   --  @param Line_Height A text row's height in pixels.
   --  @return Where the frame's parts are.
   function Layout_Of
     (View        : State;
      Width       : Natural;
      Height      : Natural;
      Line_Height : Positive)
      return Frame_Layout;

   --  Draw one frame.
   --
   --  @param View What to show.
   --  @param Layout Where, from Layout_Of.
   --  @param Hover_X The pointer's X, or -1.
   --  @param Hover_Y The pointer's Y, or -1.
   --  @param Rectangles Receives the frame's rectangles.
   --  @param Triangles Receives the copy arrows.
   --  @param Text Receives the frame's text.
   procedure Build
     (View       : State;
      Layout     : Frame_Layout;
      Hover_X    : Integer;
      Hover_Y    : Integer;
      Rectangles : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Triangles  : in out Guikit.Draw.Triangle_Command_Vectors.Vector;
      Text       : in out Guikit.Draw.Text_Command_Vectors.Vector);

   --  Go to the next or the previous change and scroll it into view.
   --
   --  @param View The comparison.
   --  @param Layout The frame's layout.
   --  @param Forward Towards the end (True) or the start.
   procedure Go
     (View    : in out State;
      Layout  : Frame_Layout;
      Forward : Boolean);

   --  Copy a change to a side (Files.Diffing.Copy_Change) and stay where
   --  the view was.
   --
   --  @param View The comparison.
   --  @param Layout The frame's layout.
   --  @param Change Which change; 0 does nothing.
   --  @param To The side that receives the other side's lines.
   procedure Copy
     (View   : in out State;
      Layout : Frame_Layout;
      Change : Natural;
      To     : Files.Diffing.Side);

   --  Take back the last copy.
   --
   --  @param View The comparison.
   --  @param Layout The frame's layout.
   procedure Undo (View : in out State; Layout : Frame_Layout);

   --  Switch between ignoring whitespace (the default) and comparing it.
   --
   --  @param View The comparison.
   --  @param Layout The frame's layout.
   procedure Toggle_Whitespace (View : in out State; Layout : Frame_Layout);

   --  Write every changed side over its file; the status line says how it
   --  went. A file another program changed since it was read is not written
   --  at first: the status line says so, and saving again writes over it.
   --
   --  @param View The comparison.
   procedure Save (View : in out State);

   --  Scroll by rows (positive: down) and by columns (positive: right),
   --  within what there is.
   --
   --  @param View The comparison.
   --  @param Layout The frame's layout.
   --  @param Rows Rows to scroll by.
   --  @param Columns Columns to scroll by.
   procedure Scroll_By
     (View    : in out State;
      Layout  : Frame_Layout;
      Rows    : Integer;
      Columns : Integer := 0);

   --  A press of the left button: a bar button, a copy arrow, a row, whose
   --  change becomes the current one, or the scrollbar: its thumb is taken
   --  hold of (Drag_To, until End_Drag), beside it the view goes a page on.
   --
   --  @param View The comparison.
   --  @param Layout The frame's layout.
   --  @param X The pointer's X in frame pixels.
   --  @param Y The pointer's Y in frame pixels.
   procedure Click
     (View   : in out State;
      Layout : Frame_Layout;
      X      : Integer;
      Y      : Integer);

   --  The pointer moved with the left button held: the scrollbar's thumb goes
   --  along, when it was taken hold of.
   --
   --  @param View The comparison.
   --  @param Layout The frame's layout.
   --  @param Y The pointer's Y in frame pixels, which may be outside.
   procedure Drag_To
     (View   : in out State;
      Layout : Frame_Layout;
      Y      : Integer);

   --  The left button was let go.
   --
   --  @param View The comparison.
   procedure End_Drag (View : in out State);

   --  The window is asked to close. With unsaved changes the first asking
   --  only warns in the status line; asking again discards them.
   --
   --  @param View The comparison.
   --  @return Whether to close now.
   function Close_Requested (View : in out State) return Boolean;

   --  @param View A comparison.
   --  @return The window's title: the two files' names.
   function Title (View : State) return String;

end Files.Diff_Frames;
