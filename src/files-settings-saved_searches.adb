with Ada.Strings.Unbounded;

package body Files.Settings.Saved_Searches is
   use Ada.Strings.Unbounded;

   function Index_Of (Settings : Settings_Model; Name : String) return Natural is
   begin
      for Index in Settings.Searches.First_Index .. Settings.Searches.Last_Index loop
         if Settings.Searches (Index).Name = Name then
            return Index;
         end if;
      end loop;
      return 0;
   end Index_Of;

   function Names (Settings : Settings_Model) return String_Vectors.Vector is
   begin
      return Result : String_Vectors.Vector do
         for Item of Settings.Searches loop
            Result.Append (Item.Name);
         end loop;
      end return;
   end Names;

   procedure Save (Settings : in out Settings_Model; Item : Saved_Search) is
      Index : constant Natural := Index_Of (Settings, To_String (Item.Name));
   begin
      if not Saved_Search_Is_Valid (Item) then
         return;
      elsif Index = 0 then
         Settings.Searches.Append (Item);
      else
         Settings.Searches.Replace_Element (Index, Item);
      end if;
   end Save;

   procedure Rename (Settings : in out Settings_Model; Name : String; New_Name : String) is
      Index : constant Natural := Index_Of (Settings, Name);
      Item  : Saved_Search;
   begin
      if Index = 0 or else Index_Of (Settings, New_Name) /= 0 then
         return;
      end if;
      Item := Settings.Searches.Element (Index);
      Item.Name := To_Unbounded_String (New_Name);
      if Saved_Search_Is_Valid (Item) then
         Settings.Searches.Replace_Element (Index, Item);
      end if;
   end Rename;

   procedure Remove (Settings : in out Settings_Model; Name : String) is
      Index : constant Natural := Index_Of (Settings, Name);
   begin
      if Index /= 0 then
         Settings.Searches.Delete (Index);
      end if;
   end Remove;

end Files.Settings.Saved_Searches;
