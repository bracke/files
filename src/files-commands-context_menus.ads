with Files.UI_Types;

--  Which commands the right-click context menus show, in order, with their
--  separators: the item menu, the empty-area menu and the column-header
--  menu. Shared by the renderer (layout and hit test), the controller
--  (keyboard navigation and activation) and command status.
package Files.Commands.Context_Menus is

   --  The rows the right-click context menu shows for a target, in order --
   --  command rows interleaved with separator dividers. Shared by the renderer
   --  (which lays them out and hit-tests them) and the controller (which
   --  navigates and activates them by keyboard) so both agree on the set.
   --  The bound keeps headroom over the longest menu, an item's, so the fixed
   --  arrays never overflow: the suite builds every menu
   --  there is (Test_Every_Context_Menu_Fits). A row that cannot work where the menu opened is left
   --  out, not greyed: the trash's menus hold only what acts on trashed
   --  items, and no other view's menu mentions the trash or the Recent list.
   Max_Context_Menu_Rows : constant := 64;

   type Context_Menu_Row_Kind is (Menu_Command, Menu_Separator);

   type Context_Menu_Row is record
      Kind    : Context_Menu_Row_Kind := Menu_Separator;
      Command : Command_Id := No_Command;
   end record;

   type Context_Menu_Row_Array is
     array (1 .. Max_Context_Menu_Rows) of Context_Menu_Row;

   type Context_Menu_Rows is record
      Rows  : Context_Menu_Row_Array;
      Count : Natural := 0;
   end record;

   --  Return the ordered rows for a context-menu target.
   --
   --  @param Target Which context menu (item / empty area / column header).
   --  @param Listed_Elsewhere Whether the view lists items of other folders
   --  (search results, the Recent view): only there does an item's menu offer
   --  Open Containing Folder, which in a folder's own listing does nothing.
   --  @param In_Trash Whether the view shows the trash.
   --  @param In_Recent Whether the view shows the Recent list.
   --  @param Two_Files Whether the selection is two files: only then does an
   --  item's menu offer Compare.
   --  @param One_Folder Whether the selection is one folder: only then does
   --  an item's menu offer opening it in a new tab or window.
   --  @param Several Whether more than one item is selected: only then does
   --  an item's menu offer Rename Many.
   --  @param One_File Whether the selection is one file: only then does an
   --  item's menu offer its checksum.
   --  @param Pictures Whether the selection holds a picture that can be turned:
   --  only then does an item's menu offer turning it.
   --  @param Two_Folders Whether the selection is two folders: only then does
   --  an item's menu offer comparing them.
   --  @param PDFs Whether the selection is several PDFs: only then does an
   --  item's menu offer joining them.
   --  @param One_PDF Whether the selection is one PDF: only then does an
   --  item's menu offer taking pages of it.
   --  @param Sound Whether the selection is one music file: only then does an
   --  item's menu offer changing what it says of itself.
   --  @param Only_Tab Whether the tab a tab menu is for is the only one: then
   --  there are no others to close, and it has a window of its own.
   --  @param Last_Tab Whether the tab a tab menu is for is the last: then
   --  there are no tabs after it to close.
   --  @param Elevation Whether this host can open a folder as the
   --  administrator: only then do a folder's and the empty space's menus
   --  offer it.
   --  @param Split Whether the window shows two panes: only then does an
   --  item's menu offer Copy and Move to Other Pane.
   --  @param Own_Commands How many commands of their own the user has: an
   --  item's menu lists the first of them.
   --  @param Handover What the desktop can take of the selection: an item's
   --  menu offers that alone.
   --  @return The rows for that target (Count is zero for Context_Menu_None).
   function Context_Menu_Rows_For
     (Target           : Files.UI_Types.Context_Menu_Target;
      Listed_Elsewhere : Boolean;
      In_Trash         : Boolean := False;
      In_Recent        : Boolean := False;
      Two_Files        : Boolean := False;
      One_Folder       : Boolean := False;
      Several          : Boolean := False;
      One_File         : Boolean := False;
      Pictures         : Boolean := False;
      Two_Folders      : Boolean := False;
      PDFs             : Boolean := False;
      One_PDF          : Boolean := False;
      Sound            : Boolean := False;
      Last_Tab         : Boolean := False;
      Only_Tab         : Boolean := False;
      Elevation        : Boolean := False;
      Split            : Boolean := False;
      Own_Commands     : Natural := 0;
      Handover         : Files.UI_Types.Handover_Offers := (others => <>))
      return Context_Menu_Rows;

end Files.Commands.Context_Menus;
