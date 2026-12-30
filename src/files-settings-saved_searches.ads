--  The searches kept under a name: finding, saving, renaming and removing
--  one. No two have the same name.
package Files.Settings.Saved_Searches is

   --  @param Settings Settings to look in.
   --  @param Name A search's name.
   --  @return Its place in Settings.Searches; 0 when none has that name.
   function Index_Of (Settings : Settings_Model; Name : String) return Natural;

   --  @param Settings Settings to read.
   --  @return The searches' names, in their order.
   function Names (Settings : Settings_Model) return String_Vectors.Vector;

   --  Keep Item, in place of the one with its name when there is one. One
   --  that cannot be stored (no name or folder, a line break) is not kept.
   --
   --  @param Settings Settings to update.
   --  @param Item The search.
   procedure Save (Settings : in out Settings_Model; Item : Saved_Search);

   --  Give a search another name, in its place. Nothing happens when there
   --  is none of the name, or the new one is taken or cannot be stored.
   --
   --  @param Settings Settings to update.
   --  @param Name The search's name.
   --  @param New_Name What it is called from now on.
   procedure Rename (Settings : in out Settings_Model; Name : String; New_Name : String);

   --  Keep a search no longer.
   --
   --  @param Settings Settings to update.
   --  @param Name The search's name.
   procedure Remove (Settings : in out Settings_Model; Name : String);

end Files.Settings.Saved_Searches;
