with Ada.Containers.Vectors;

with Files.Model.Tabs;

--  The windows and tabs open when files last ended, kept beside the
--  settings file (session.conf): files started with no folder named opens
--  them again. For each window a line "window", then one line a tab ("tab="
--  and its folder), in order, and its shown one ("active=" and its number).
--  A window split in two panes (F3) follows with a line "pane" and the right
--  pane's tabs, written the same way, and "focus=pane" when that pane was
--  the one in use. The tabs closed in it, which can still be opened again,
--  follow as "closed=", the place each had among the tabs, a colon and its
--  folder, the last one closed last. What else a tab, open or closed, opens
--  again with comes after its line, the paths one a line: "back=" and "forward=",
--  "selected=" and the one of them last chosen, "primary=", and "scroll=".
--  It is written when the last browser window goes, with every window going
--  then; a start takes it (Take), so a second files started meanwhile opens
--  as a plain start does.
package Files.Session is

   --  A tab closed, and its place among the tabs.
   type Closed_Folder is record
      Kept  : Files.Model.Tabs.Kept_Tab;
      Place : Positive := 1;
   end record;

   package Closed_Vectors is new Ada.Containers.Vectors (Positive, Closed_Folder);

   --  One window's tabs.
   type Saved_Tabs is record
      Tabs   : Files.Model.Tabs.Kept_Vectors.Vector;
      Active : Positive := 1;
      --  The right pane's tabs, when the window was split; none otherwise.
      Pane_Tabs    : Files.Model.Tabs.Kept_Vectors.Vector;
      Pane_Active  : Positive := 1;
      --  The right pane was the one in use.
      Pane_Focused : Boolean := False;
      --  The tabs closed in it, the last one last.
      Closed       : Closed_Vectors.Vector;
   end record;

   package Window_Vectors is new Ada.Containers.Vectors (Positive, Saved_Tabs);

   --  Whether a session holds more than a plain start opens: two windows or
   --  more, or a window with two tabs or more, or a split one.
   --
   --  @param Windows The session's windows.
   --  @return True when it is worth opening again.
   function Worth_Restoring (Windows : Window_Vectors.Vector) return Boolean;

   --  Keep Windows for the next start. A write that fails keeps the old
   --  file; it is not reported: nothing is lost but the tabs.
   --
   --  @param Settings_Path The settings file's path; "" keeps nothing.
   --  @param Windows The windows, each with its tabs.
   procedure Save (Settings_Path : String; Windows : Window_Vectors.Vector);

   --  The windows kept, with only the folders still there (a shown tab
   --  whose folder is gone gives way to the first, a window with none is
   --  left out), and the file removed: taken once.
   --
   --  @param Settings_Path The settings file's path; "" gives none.
   --  @return The windows; none when there is no file or it cannot be read.
   function Take (Settings_Path : String) return Window_Vectors.Vector;

private

   --  Where the session is kept for a settings file.
   --
   --  @param Settings_Path The settings file's path; "" when settings are not kept.
   --  @return The session file's path, beside it; "" when there is none.
   function Path_For (Settings_Path : String) return String;

   --  The file's text for Windows. A folder whose name holds a line end is
   --  left out, with the shown tab's number following. What tabs open
   --  again with beside their folders is written while the text stays below
   --  what Take reads, for the open ones first, then the last ones closed: a
   --  tab with too much selected keeps its history alone.
   --
   --  @param Windows The windows.
   --  @return The text.
   function Text_Of (Windows : Window_Vectors.Vector) return String;

   --  The windows a session file's text names; lines it does not know are
   --  passed over, a shown tab out of range is the first, and tabs before
   --  any "window" line are a first window's.
   --
   --  @param Text The file's text.
   --  @return The windows, in order; a window naming no tab is left out.
   function Parse (Text : String) return Window_Vectors.Vector;

end Files.Session;
