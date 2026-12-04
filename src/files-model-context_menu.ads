--  The right-click menu: where it opened, what it was opened on, and its
--  keyboard highlight.
package Files.Model.Context_Menu is

   --  Open the right-click context menu at the given window position.
   --
   --  @param Model Model to update.
   --  @param X Window-space X coordinate of the cursor.
   --  @param Y Window-space Y coordinate of the cursor.
   --  @param Target Whether the menu is anchored on the selection, the empty
   --    grid, or the details-view column header.
   procedure Open
     (Model  : in out Window_Model;
      X      : Natural;
      Y      : Natural;
      Target : Context_Menu_Target);

   --  Close the right-click context menu.
   --
   --  @param Model Model to update.
   procedure Close
     (Model : in out Window_Model);

   --  Return whether the context menu is open.
   --
   --  @param Model Model to inspect.
   --  @return True when the context menu is open.
   function Is_Open
     (Model : Window_Model)
      return Boolean;

   --  Return the anchor X coordinate.
   --
   --  @param Model Model to inspect.
   --  @return The context menu's anchor X coordinate in pixels.
   function X
     (Model : Window_Model)
      return Natural;

   --  Return the anchor Y coordinate.
   --
   --  @param Model Model to inspect.
   --  @return The context menu's anchor Y coordinate in pixels.
   function Y
     (Model : Window_Model)
      return Natural;

   --  Return whether the menu was opened on an item or the empty area.
   --
   --  @param Model Model to inspect.
   --  @return Whether the menu targets an item or the empty area.
   function Target_Of
     (Model : Window_Model)
      return Context_Menu_Target;

   --  Which of the context menu's rows the keyboard may highlight: its
   --  enabled command rows, not its separators or disabled entries.
   type Row_Flags is array (Positive range <>) of Boolean;

   --  Move the keyboard highlight Step selectable rows (Selectable) down,
   --  or up for a negative Step, from the row highlighted -- from before
   --  the first row, or after the last, when none is -- stopping at the
   --  first or last selectable row: Step 1 and -1 are Down and Up, a Step
   --  as long as the menu is End or Home. Nothing selectable leaves it put.
   --
   --  @param Model Model to update.
   --  @param Selectable Per row, whether it can be highlighted.
   --  @param Step Selectable rows to move by; negative moves up.
   procedure Move_Highlight
     (Model      : in out Window_Model;
      Selectable : Row_Flags;
      Step       : Integer);

   --  The one-based index of the keyboard-highlighted context-menu row, or 0
   --  when none is highlighted (e.g. a menu opened by mouse and not yet arrowed).
   --
   --  @param Model Model to inspect.
   --  @return Highlighted row index, or 0.
   function Highlight
     (Model : Window_Model)
      return Natural;

end Files.Model.Context_Menu;
