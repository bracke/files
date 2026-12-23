with Ada.Containers.Vectors;
--  A window's tabs, and new windows, as the model sees them: a command asks
--  (Request), and the window layer, which holds the windows and each one's
--  tabs, takes the request (Take_Request) and carries it out. The window
--  layer also tells the model the tabs it shows (Set_Tabs), for the tab bar.
package Files.Model.Tabs is

   type Request_Kind is
     (No_Request,
      --  A browser window of its own showing Path.
      New_Window,
      --  A tab after this one showing Path, made the active one.
      New_Tab,
      --  This tab closed; the window too when it is the last.
      Close_Tab,
      Next_Tab,
      Previous_Tab,
      --  The Tab-th tab made the active one.
      Select_Tab,
      --  The Tab-th tab closed.
      Close_Tab_At,
      --  The Tab-th tab moved to be the To-th.
      Move_Tab,
      --  The Tab-th tab (0: the shown one) moved into a window of its own.
      Detach_Tab,
      --  Every tab but the shown one closed.
      Close_Other_Tabs,
      --  The tabs after the shown one closed.
      Close_Tabs_Right,
      --  The tab closed last opened again, where it was.
      Reopen_Tab,
      --  A second pane beside this one opened, showing this folder, or the
      --  second pane closed.
      Toggle_Split,
      --  The other pane made the active one.
      Switch_Pane,
      --  The Tab-th tab shown and its right-click menu opened at X, Y.
      Tab_Menu);

   type Request is record
      Kind : Request_Kind := No_Request;
      Path : UString;
      Tab  : Natural := 0;
      To   : Natural := 0;
      X    : Natural := 0;
      Y    : Natural := 0;
   end record;

   --  Ask the window layer for something; a later request replaces one not
   --  yet taken.
   --
   --  @param Model Model to update.
   --  @param Wanted What is asked.
   procedure Ask (Model : in out Window_Model; Wanted : Request);

   --  Tell the model whether its window shows two panes, and the folder the
   --  other one shows: Copy and Move to Other Pane go there.
   --
   --  @param Model Model to update.
   --  @param Split Whether the window is split.
   --  @param Other The other pane's folder; "" when not split.
   procedure Set_Other_Pane (Model : in out Window_Model; Split : Boolean; Other : String);

   --  @param Model Model to inspect.
   --  @return The folder the other pane shows; "" when not split.
   function Other_Pane (Model : Window_Model) return String;

   --  Take the request Ask left: once, then No_Request until the next.
   --
   --  @param Model Model to update.
   --  @return The request.
   function Take_Request (Model : in out Window_Model) return Request;

   --  Tell the model where the shown tab, being dragged, would go if let go
   --  now, for the tab bar to mark: Target and Window both unset when no tab
   --  is dragged.
   --
   --  @param Model Model to update.
   --  @param Target The place it would move to, counted from 1; 0 for none.
   --  @param Window True when it would go into a window of its own.
   --  @param Joins True when the tab is another window's, which would come in
   --    before the Target-th here (one past the last: after it).
   procedure Set_Drag
     (Model : in out Window_Model; Target : Natural; Window : Boolean; Joins : Boolean := False);

   --  What a tab closed, or open as files ended, is opened again with: its folder, where Back and
   --  Forward go from it, the items selected and how far it was scrolled.
   type Kept_Tab is record
      Path     : UString;
      Back     : Files.Types.String_Vectors.Vector;
      Forward  : Files.Types.String_Vectors.Vector;
      Selected : Files.Types.String_Vectors.Vector;
      Primary  : UString;
      Scroll   : Natural := 0;
   end record;

   package Kept_Vectors is new Ada.Containers.Vectors (Positive, Kept_Tab);

   --  @param Model A tab's model, before it is closed.
   --  @return What to open it again with.
   function Keep (Model : Window_Model) return Kept_Tab;

   --  Give a model just opened on Kept's folder the rest of it; items gone
   --  since are not selected.
   --
   --  @param Model Model to update.
   --  @param Kept What Keep kept.
   procedure Bring_Back (Model : in out Window_Model; Kept : Kept_Tab);

   --  Tell the model the tabs its window shows, for the tab bar.
   --
   --  @param Model Model to update.
   --  @param Paths Each tab's folder, in order; a tab is named by Name_For.
   --  @param Active Which of them is this model's.
   --  @param First The first one the bar shows, when it is scrolled.
   --  @param Can_Reopen Whether the window has a closed tab to open again.
   procedure Set_Tabs
     (Model  : in out Window_Model;
      Paths  : Files.Types.String_Vectors.Vector;
      Active : Positive;
      First  : Positive := 1;
      Can_Reopen : Boolean := False);

   --  @param Model Model to inspect.
   --  @return The number of the window's tabs (1 when it has not been told them).
   function Count (Model : Window_Model) return Positive;

   --  The name a tab shows for a folder: its last part, or the path itself
   --  at a root.
   --
   --  @param Path The folder's path.
   --  @return The tab's name.
   function Name_For (Path : String) return String;

end Files.Model.Tabs;
