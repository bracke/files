--  What the suite reaches of Files.Session that is not part of its interface.
package Files.Session.Testing is

   --  @param Settings_Path The settings file's path; "" when settings are not kept.
   --  @return The session file's path, beside it; "" when there is none.
   function Path_For (Settings_Path : String) return String;

   --  @param Text A session file's text.
   --  @return The windows it names, in order.
   function Parse (Text : String) return Window_Vectors.Vector;

   --  @param Windows The windows.
   --  @return The session file's text for them.
   function Text_Of (Windows : Window_Vectors.Vector) return String;

   --  @param Settings_Path The settings file's path.
   --  @param Number Which running copy.
   --  @return Its path.
   function Copy_Path (Settings_Path : String; Number : Positive) return String;

   --  Let go of the copy as a process that is killed does: its lock goes, the file stays.
   --
   --  @param Copy The copy.
   procedure Abandon (Copy : in out Running_Copy);

end Files.Session.Testing;
