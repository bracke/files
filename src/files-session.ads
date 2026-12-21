with Files.Types;

--  The tabs a window showed when it closed, kept beside the settings file
--  (session.conf): files started with no folder named opens them again.
--  One line a tab ("tab=" and its folder), in order, and the shown one
--  ("active=" and its number). The last browser window closed writes it.
package Files.Session is

   type Saved_Tabs is record
      Paths  : Files.Types.String_Vectors.Vector;
      Active : Positive := 1;
   end record;

   --  Keep Tabs for the next start. A write that fails keeps the old file;
   --  it is not reported: nothing is lost but the tabs.
   --
   --  @param Settings_Path The settings file's path; "" keeps nothing.
   --  @param Tabs The tabs.
   procedure Save (Settings_Path : String; Tabs : Saved_Tabs);

   --  The tabs kept, only the folders still there: a shown tab whose folder
   --  is gone gives way to the first.
   --
   --  @param Settings_Path The settings file's path; "" gives none.
   --  @return The tabs; none when there is no file or it cannot be read.
   function Load (Settings_Path : String) return Saved_Tabs;

private

   --  Where the session is kept for a settings file.
   --
   --  @param Settings_Path The settings file's path; "" when settings are not kept.
   --  @return The session file's path, beside it; "" when there is none.
   function Path_For (Settings_Path : String) return String;

   --  The file's text for Tabs. A folder whose name holds a line end is left
   --  out, with the shown tab's number following.
   --
   --  @param Tabs The tabs.
   --  @return The text.
   function Text_Of (Tabs : Saved_Tabs) return String;

   --  The tabs a session file's text names; lines it does not know are
   --  passed over, and a shown tab out of range is the first.
   --
   --  @param Text The file's text.
   --  @return The tabs, in order.
   function Parse (Text : String) return Saved_Tabs;

end Files.Session;
