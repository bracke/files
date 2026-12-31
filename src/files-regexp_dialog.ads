with Ada.Strings.Unbounded;

with Guikit.Draw;
with Guikit.Input;
with Guikit.Row_Form;

with Guikit.Regexp_Builder;
with Files.Regexp_Forms;

--  The regexp helper in a window without a model, the compare window: its
--  state and what keys and the pointer do to it. The main window's is an
--  overlay (Files.Overlays.Regexp_Helper); both show Files.Regexp_Forms.
package Files.Regexp_Dialog is

   --  The helper of a window; every default is the closed state. Selecting:
   --  the pointer selects in the text field that has the keyboard, once it
   --  is no longer at Press_X. Scrolling: the pointer drags the scrollbar it
   --  was pressed on. Copied is what a copy or a cut in a field
   --  took, for the window to hand to the clipboard.
   type Dialog is record
      Open      : Boolean := False;
      Draft     : Guikit.Regexp_Builder.Draft;
      Tried_On  : Guikit.Regexp_Builder.Samples;
      Form      : Guikit.Row_Form.Form;
      Selecting : Boolean := False;
      Press_X   : Integer := 0;
      Scrolling : Boolean := False;
      Copied    : Ada.Strings.Unbounded.Unbounded_String;
   end record;

   --  Where the helper's panel is.
   type Panel is record
      X, Y, Width, Height : Natural := 0;
   end record;

   --  Open the helper.
   --
   --  @param Item The helper.
   --  @param Text What is in the field it is for.
   --  @param Is_Expression Whether that is an expression already.
   --  @param Tried_On What the expression is tried on.
   procedure Start
     (Item          : in out Dialog;
      Text          : String;
      Is_Expression : Boolean;
      Tried_On      : Guikit.Regexp_Builder.Samples);

   --  Put typed or pasted text in where the keyboard is.
   --
   --  @param Item The helper.
   --  @param Text The text, one line.
   procedure Type_Text (Item : in out Dialog; Text : String);

   --  A key: every one is the helper's while it is open.
   --
   --  @param Item The helper.
   --  @param Key The key pressed.
   --  @param Modifiers The modifiers held.
   --  @return What becomes of the helper.
   function Press_Key
     (Item      : in out Dialog;
      Key       : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set)
      return Files.Regexp_Forms.Outcome;

   --  A press of the left button, on the helper as it was last drawn.
   --
   --  @param Item The helper.
   --  @param Area Its panel.
   --  @param Line_Height Text line height in pixels.
   --  @param X The pointer's X in frame pixels.
   --  @param Y The pointer's Y in frame pixels.
   --  @param Clicks Which press in a row on this spot it is, 1 to 3.
   --  @param Extend What is selected goes on to there (Shift).
   --  @return What becomes of the helper.
   function Click
     (Item        : in out Dialog;
      Area        : Panel;
      Line_Height : Positive;
      X           : Integer;
      Y           : Integer;
      Clicks      : Positive;
      Extend      : Boolean)
      return Files.Regexp_Forms.Outcome;

   --  The pointer moved with the button held.
   --
   --  @param Item The helper.
   --  @param X The pointer's X in frame pixels.
   --  @param Y The pointer's Y in frame pixels.
   procedure Drag_To (Item : in out Dialog; X, Y : Integer);

   --  Draw it, over the window's frame.
   --
   --  @param Item The helper.
   --  @param Area Its panel.
   --  @param Clip_Width The window's width.
   --  @param Clip_Height The window's height.
   --  @param Line_Height Text line height in pixels.
   --  @param Hover_X The pointer's X, -1 for none.
   --  @param Hover_Y The pointer's Y, -1 for none.
   --  @param Rectangles What to draw, added to.
   --  @param Text The text to draw, added to.
   procedure Draw
     (Item        : in out Dialog;
      Area        : Panel;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      Line_Height : Positive;
      Hover_X     : Integer;
      Hover_Y     : Integer;
      Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text        : in out Guikit.Draw.Text_Command_Vectors.Vector);

end Files.Regexp_Dialog;
