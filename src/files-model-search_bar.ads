with Files.Search_Bar;

--  The search bar under the toolbar: whether it is shown, which of its
--  controls has the keyboard, and its open menu. What is chosen in it is
--  Files.Model.Filtering's.
package Files.Model.Search_Bar is

   --  Show the bar and give the filter field the keyboard, or put the bar
   --  away; what is chosen in it stays.
   --
   --  @param Model Model to update.
   procedure Toggle (Model : in out Window_Model);

   --  Show the bar; the keyboard stays where it is.
   --
   --  @param Model Model to update.
   procedure Show (Model : in out Window_Model);

   --  @param Model Model to inspect.
   --  @return True while the bar is shown.
   function Is_Open (Model : Window_Model) return Boolean;

   --  Whether Escape puts the bar away now: it is shown, and no other field
   --  than the filter, rename or new item has the keyboard.
   --
   --  @param Model Model to inspect.
   --  @return True when it does.
   function Escape_Closes (Model : Window_Model) return Boolean;

   --  Give a control of the shown bar the keyboard.
   --
   --  @param Model Model to update.
   --  @param Which The control.
   procedure Give_Keyboard (Model : in out Window_Model; Which : Files.Search_Bar.Control);

   --  Give the keyboard back to the items.
   --
   --  @param Model Model to update.
   procedure Take_Keyboard (Model : in out Window_Model);

   --  @param Model Model to inspect.
   --  @return True when one of the bar's controls has the keyboard.
   function Has_Keyboard (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @return The control that has the keyboard, or had it last.
   function Focused (Model : Window_Model) return Files.Search_Bar.Control;

   --  Open one of the bar's menus, the option chosen highlighted.
   --
   --  @param Model Model to update.
   --  @param Which The menu.
   procedure Open_Menu (Model : in out Window_Model; Which : Files.Search_Bar.Menu);

   --  Close the open menu.
   --
   --  @param Model Model to update.
   procedure Close_Menu (Model : in out Window_Model);

   --  @param Model Model to inspect.
   --  @return True while a menu is open.
   function Menu_Is_Open (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @return The open menu, or the one open last.
   function Menu_Of (Model : Window_Model) return Files.Search_Bar.Menu;

   --  @param Model Model to inspect.
   --  @return The open menu's highlighted option.
   function Highlight (Model : Window_Model) return Positive;

   --  Move the highlight, stopping at the first and last option.
   --
   --  @param Model Model to update.
   --  @param Delta_Value Options to move by.
   procedure Move_Highlight (Model : in out Window_Model; Delta_Value : Integer);

end Files.Model.Search_Bar;
