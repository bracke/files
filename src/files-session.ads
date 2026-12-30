with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;
with Files.Model.Tabs;
with Hostkit.Lease_Files;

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
--  While files runs, each process keeps its own copy too
--  (session-running-1.conf and on), under a lock that goes with the process:
--  one found without its lock was left by a files that did not end by itself
--  (the display server gone, the computer switched off), and is opened again
--  by the next start that takes a session.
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

   --  Keep Windows for the next start. A write that fails keeps the old
   --  file; it is not reported: nothing is lost but the tabs.
   --
   --  @param Settings_Path The settings file's path; "" keeps nothing.
   --  @param Windows The windows, each with its tabs.
   procedure Save (Settings_Path : String; Windows : Window_Vectors.Vector);

   --  The windows kept, with only the folders still there (a shown tab
   --  whose folder is gone gives way to the first, a window with none is
   --  left out), and the file removed: taken once. After them those of every
   --  copy a files that did not end by itself left behind, taken likewise.
   --
   --  @param Settings_Path The settings file's path; "" gives none.
   --  @return The windows; none when there is no file or it cannot be read.
   function Take (Settings_Path : String) return Window_Vectors.Vector;

   --  This process's copy of what is open while it runs.
   type Running_Copy is limited private;

   --  Note what is open now. It is written once two calls in a row were told
   --  the same and the copy holds something else, so a view being scrolled
   --  waits for no disk; with no windows, the copy is removed. A copy that
   --  cannot be made is not tried again.
   --
   --  @param Copy The process's copy.
   --  @param Settings_Path The settings file's path; "" keeps nothing.
   --  @param Windows The windows open, each with its tabs.
   procedure Note_Open
     (Copy : in out Running_Copy; Settings_Path : String; Windows : Window_Vectors.Vector);

   --  Remove the copy: files ends by itself, and Save keeps what was open.
   --
   --  @param Copy The process's copy.
   procedure End_Copy (Copy : in out Running_Copy);

private

   type Running_Copy is limited record
      Lock    : Hostkit.Lease_Files.Lease;
      Path    : Ada.Strings.Unbounded.Unbounded_String;
      --  What the last call was told, and what the file holds.
      Told    : Ada.Strings.Unbounded.Unbounded_String;
      Written : Ada.Strings.Unbounded.Unbounded_String;
      --  The file's length: a shorter text is filled up to it with empty lines.
      Size    : Natural := 0;
      Refused : Boolean := False;
   end record;

   --  How many copies there may be: processes running, and ended without one.
   Max_Copies : constant := 64;

   --  @param Settings_Path The settings file's path.
   --  @param Number Which copy.
   --  @return Its path, beside the settings file.
   function Copy_Path (Settings_Path : String; Number : Positive) return String;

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
