with Ada.Strings.Unbounded;

with Guikit.Diff_View;
with Guikit.Draw;
with Guikit.Input;
with Guikit.Text_Fields;
with Guikit.Text_Preview;

with Files.Diffing;
with Files.Quick_Look;
with Files.Regexp_Dialog;
with Files.Search_Bar;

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
      --  The search: the field it is typed in, whether that has the
      --  keyboard, what was found and which of it is shown. Search_Drag: the
      --  pointer selects in it, once it is no longer at Search_Press.
      Search         : Guikit.Text_Fields.Field_State;
      Searching      : Boolean := False;
      Search_Drag    : Boolean := False;
      Search_Press   : Integer := 0;
      --  Whether it is a regular expression, whether searching for it was cut
      --  short, and the helper that puts one together.
      Pattern        : Boolean := False;
      Cut_Short      : Boolean := False;
      Helper         : Files.Regexp_Dialog.Dialog;
      Matches        : Guikit.Diff_View.Match_Vectors.Vector;
      Current_Match  : Natural := 0;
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
      --  What is selected, as in a preview's text (Files.Quick_Look): the
      --  side it is of, what the press selected by and Held, what it
      --  selected, Selected with what a drag or Shift added; Selecting while
      --  the button is down.
      Selected_Side  : Files.Diffing.Side := Files.Diffing.Left_Side;
      Selected_By    : Files.Quick_Look.Selection_Unit := Files.Quick_Look.By_Character;
      Held           : Guikit.Text_Preview.Selection;
      Selected       : Guikit.Text_Preview.Selection;
      Selecting      : Boolean := False;
      --  The right-click menu: where it was opened, on which side's text, and
      --  the row the arrow keys are at, 0 for none.
      Menu_Open      : Boolean := False;
      Menu_X         : Natural := 0;
      Menu_Y         : Natural := 0;
      Menu_Side      : Files.Diffing.Side := Files.Diffing.Left_Side;
      Menu_Row       : Natural := 0;
      --  What is selected is to go to the clipboard, which the window does;
      --  Copied is what a copy or a cut in the search field took.
      Copy_Wanted    : Boolean := False;
      Copied         : Ada.Strings.Unbounded.Unbounded_String;
   end record;

   type Box is record
      X, Y, Width, Height : Natural := 0;
   end record;

   type Button_Boxes is array (Button) of Box;

   type Pattern_Boxes is array (Files.Search_Bar.Pattern_Control) of Box;

   --  Where a frame's parts are, in pixels.
   type Frame_Layout is record
      Width       : Natural := 0;
      Height      : Natural := 0;
      Line_Height : Positive := 20;
      Bar_Height  : Natural := 0;
      Buttons     : Button_Boxes;
      --  The search field: its box, in it where what is typed begins and the
      --  room it has, and the room after that for the count of matches.
      Search      : Box;
      Search_X    : Natural := 0;
      Search_W    : Natural := 0;
      Count_W     : Natural := 0;
      --  The buttons beside it, and the helper's panel once that is open.
      Patterns    : Pattern_Boxes;
      Helper      : Files.Regexp_Dialog.Panel;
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

   --  Where the pointer is in the frame, and what it does: both -1 where it
   --  is not. Press_X and Press_Y are where the button held down was
   --  pressed, -1 while none is; Rested that it has lain still long enough
   --  for a tooltip.
   type Pointer_State is record
      X       : Integer := -1;
      Y       : Integer := -1;
      Press_X : Integer := -1;
      Press_Y : Integer := -1;
      Rested  : Boolean := False;
   end record;

   --  What a frame draws: its base, and over that a tooltip.
   type Frame is record
      Rectangles         : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Triangles          : Guikit.Draw.Triangle_Command_Vectors.Vector;
      Text               : Guikit.Draw.Text_Command_Vectors.Vector;
      Overlay_Rectangles : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Overlay_Text       : Guikit.Draw.Text_Command_Vectors.Vector;
   end record;

   --  Draw the window's frame.
   --
   --  @param View The state; the open helper notes where its controls are.
   --  @param Layout The frame's layout.
   --  @param Pointer Where the pointer is.
   --  @param Drawn What to draw, added to.
   procedure Build
     (View    : in out State;
      Layout  : Frame_Layout;
      Pointer : Pointer_State;
      Drawn   : in out Frame);

   --  Put the keyboard in the search field; nothing when there are no texts
   --  to search.
   --
   --  @param View The state.
   procedure Focus_Search (View : in out State);

   --  Put typed or pasted text in at the search field's caret, search both
   --  texts for what it holds then, and show the first match from the one
   --  shown on, or from the rows on screen. Nothing while the field does not
   --  have the keyboard. While the regexp helper is open it is typed there.
   --
   --  @param View The state.
   --  @param Layout The frame's layout.
   --  @param Content The text; it goes in up to its first control character.
   procedure Type_Text
     (View    : in out State;
      Layout  : Frame_Layout;
      Content : String);

   --  Offer a key to the search: Enter and F3 go to the next match, with
   --  Shift to the previous one, and Escape ends the search; while the field
   --  has the keyboard its caret keys and deletions are the field's, and
   --  Space and the letters are left to Type_Text.
   --
   --  @param View The state.
   --  @param Layout The frame's layout.
   --  @param Key The key.
   --  @param Modifiers The modifiers held with it.
   --  @return True when the key was the search's, which is all it does then.
   function Search_Key
     (View      : in out State;
      Layout    : Frame_Layout;
      Key       : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set)
      return Boolean;

   --  A key for the regexp helper, which has every key while it is open.
   --
   --  @param View The state.
   --  @param Layout The frame's layout.
   --  @param Key The key.
   --  @param Modifiers The modifiers held with it.
   --  @return Whether the helper took it.
   function Helper_Key
     (View      : in out State;
      Layout    : Frame_Layout;
      Key       : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set)
      return Boolean;

   --  The wheel was turned: the regexp helper's rows scroll while it is open,
   --  else the view (Scroll_By).
   --
   --  @param View The state.
   --  @param Layout The frame's layout.
   --  @param Rows Rows to scroll by (positive: down).
   procedure Turn_Wheel (View : in out State; Layout : Frame_Layout; Rows : Integer);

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
   --  A press on a side's text begins to select there: the second in a row
   --  its word, the third its line, as one on the line's number does. With
   --  the menu open a press is the menu's alone: it runs the row it is on,
   --  and beside the menu closes it; with the regexp helper open it is the
   --  helper's alone.
   --
   --  @param View The comparison.
   --  @param Layout The frame's layout.
   --  @param X The pointer's X in frame pixels.
   --  @param Y The pointer's Y in frame pixels.
   --  @param Clicks Which press in a row on this spot it is, 1 to 3.
   --  @param Extend What is selected goes on to there (Shift).
   procedure Click
     (View   : in out State;
      Layout : Frame_Layout;
      X      : Integer;
      Y      : Integer;
      Clicks : Positive := 1;
      Extend : Boolean := False);

   --  The pointer moved with the left button held: the scrollbar's thumb goes
   --  along, when it was taken hold of, or what is selected goes on to there.
   --
   --  @param View The comparison.
   --  @param Layout The frame's layout.
   --  @param X The pointer's X in frame pixels, which may be outside.
   --  @param Y Its Y, likewise.
   procedure Drag_To
     (View   : in out State;
      Layout : Frame_Layout;
      X      : Integer;
      Y      : Integer);

   --  One step of scrolling on under a selection dragged past the texts'
   --  top or bottom, or past its side's edges.
   --
   --  @param View The comparison.
   --  @param Layout The frame's layout.
   --  @param X The pointer's X in frame pixels.
   --  @param Y The pointer's Y in frame pixels.
   --  @return Whether it scrolled.
   function Auto_Scroll
     (View   : in out State;
      Layout : Frame_Layout;
      X      : Integer;
      Y      : Integer)
      return Boolean;

   --  @param View A comparison.
   --  @return Whether any text is selected.
   function Has_Selection (View : State) return Boolean;

   --  Select all of the side last pressed on, the left before any was.
   --
   --  @param View The comparison.
   procedure Select_All (View : in out State);

   --  Open the right-click menu where the pointer is on a side's text; it
   --  closes one that is open first.
   --
   --  @param View The comparison.
   --  @param Layout The frame's layout.
   --  @param X The pointer's X in frame pixels.
   --  @param Y The pointer's Y in frame pixels.
   procedure Right_Click
     (View   : in out State;
      Layout : Frame_Layout;
      X      : Integer;
      Y      : Integer);

   --  A key for the menu: the Menu key and Shift+F10 open it, and open it has
   --  every key: arrows, Home and End choose a row, Enter runs it, Escape
   --  closes it.
   --
   --  @param View The comparison.
   --  @param Layout The frame's layout.
   --  @param Key The key pressed.
   --  @param Modifiers The modifiers held.
   --  @return Whether the key was the menu's.
   function Menu_Key
     (View      : in out State;
      Layout    : Frame_Layout;
      Key       : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set)
      return Boolean;

   --  Select nothing.
   --
   --  @param View The comparison.
   procedure Clear_Selection (View : in out State);

   --  @param View A comparison.
   --  @param Line_Break What to put between two lines.
   --  @return What is selected, as it stands in the file.
   function Selected_Text (View : State; Line_Break : String) return String;

   --  A key that selects, copies or cuts in the search field while it has the
   --  keyboard; what it takes is Copied.
   --
   --  @param View The comparison.
   --  @param Layout The frame's layout.
   --  @param Key The key pressed.
   --  @param Modifiers The modifiers held.
   --  @return Whether the key was the field's.
   function Field_Key
     (View      : in out State;
      Layout    : Frame_Layout;
      Key       : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set)
      return Boolean;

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
