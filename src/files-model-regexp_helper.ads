with Guikit.Input;
with Guikit.Row_Form;

with Guikit.Regexp_Builder;

--  The regexp helper: a dialog over the window that puts a regular
--  expression together from blocks. This holds what it is at and the form
--  that shows it; Files.Overlays.Regexp_Helper makes the form's rows and
--  has a change in them followed.
package Files.Model.Regexp_Helper is

   --  Open the helper.
   --
   --  @param Model Model to update.
   --  @param Draft What it starts from.
   procedure Open (Model : in out Window_Model; Draft : Guikit.Regexp_Builder.Draft);

   --  Close the helper, forgetting what it was at.
   --
   --  @param Model Model to update.
   procedure Close (Model : in out Window_Model);

   --  @param Model Model to inspect.
   --  @return True while the helper is open.
   function Is_Open (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @return What the helper is at.
   function Draft_Of (Model : Window_Model) return Guikit.Regexp_Builder.Draft;

   --  Have the helper at another draft; its rows are made again.
   --
   --  @param Model Model to update.
   --  @param Draft The draft.
   procedure Set_Draft (Model : in out Window_Model; Draft : Guikit.Regexp_Builder.Draft);

   --  @param Model Model to inspect.
   --  @return True when the form's rows show the draft and the folder as
   --    they are.
   function Is_Listed (Model : Window_Model) return Boolean;

   --  Hand the form its rows.
   --
   --  @param Model Model to update.
   --  @param Rows The rows for the draft and the folder as they are.
   procedure List (Model : in out Window_Model; Rows : Guikit.Row_Form.Row_Vectors.Vector);

   --  What the expression is tried on: in a preview's own window the lines of
   --  its text, else the names in the folder shown, or in the results.
   --
   --  @param Model Model to inspect.
   --  @return The names as they are listed, or the lines that have a text.
   function Tried_On (Model : Window_Model) return Guikit.Regexp_Builder.Samples;

   --  @param Model Model to update.
   --  @param Key Key of the control that is given the keyboard.
   procedure Focus_On (Model : in out Window_Model; Key : String);

   --  @param Model Model to inspect.
   --  @return True while a text field of the form has the keyboard.
   function In_Text (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @return True while a box's list is open.
   function List_Is_Open (Model : Window_Model) return Boolean;

   --  Close the open list, choosing nothing.
   --
   --  @param Model Model to update.
   procedure Close_List (Model : in out Window_Model);

   --  Take typed text as a jump in the open list.
   --
   --  @param Model Model to update.
   --  @param Text The text.
   procedure Type_In_List (Model : in out Window_Model; Text : String);

   --  Put text in the field that has the keyboard.
   --
   --  @param Model Model to update.
   --  @param Text The field's whole text.
   procedure Set_Text (Model : in out Window_Model; Text : String);

   --  Offer the form a key.
   --
   --  @param Model Model to update.
   --  @param Key The key.
   --  @param Modifiers What is held with it.
   --  @return False when it is not the form's.
   function Handle_Key
     (Model     : in out Window_Model;
      Key       : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set)
      return Boolean;

   --  Offer the helper's scrollbar a press: on its thumb it takes hold of it
   --  for Drag_Scrollbar, beside the thumb it turns a page.
   --
   --  @param Model Model to update.
   --  @param X Pointer X in pixels.
   --  @param Y Pointer Y in pixels.
   --  @return Whether the press was on the bar.
   function Press_Scrollbar (Model : in out Window_Model; X, Y : Integer) return Boolean;

   --  Have the thumb held since such a press follow the pointer.
   --
   --  @param Model Model to update.
   --  @param Y Pointer Y in pixels.
   procedure Drag_Scrollbar (Model : in out Window_Model; Y : Integer);

   --  Offer the form a press.
   --
   --  @param Model Model to update.
   --  @param X Where, in pixels.
   --  @param Y Where, in pixels.
   --  @return False when nothing is there.
   function Click (Model : in out Window_Model; X, Y : Integer) return Boolean;

   --  Scroll the blocks.
   --
   --  @param Model Model to update.
   --  @param Rows How many rows, down when positive.
   procedure Scroll (Model : in out Window_Model; Rows : Integer);

   --  @param Model Model to update.
   --  @return What was changed in the form since it was last asked.
   function Take_Change (Model : in out Window_Model) return Guikit.Row_Form.Change;

   --  Have the form drawn.
   --
   --  @param Model Model whose form it is; where it drew its controls is
   --    kept in it.
   --  @param Draw Draws it.
   procedure With_Form
     (Model : in out Window_Model;
      Draw  : not null access procedure (Form : in out Guikit.Row_Form.Form));

end Files.Model.Regexp_Helper;
