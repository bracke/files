with Files.Settings.Saved_Searches;
separate (Files.Settings.Parse)
   procedure Parse_Searches_Line
     (Key, Setting_Key, Value, Raw_Value : String; Err : out Unbounded_String)
   is
      pragma Unreferenced (Key, Raw_Value);
      Item : Saved_Search;
   begin
      Err := Null_Unbounded_String;
      --  An entry that is no search, as one a later version wrote with a
      --  choice this one does not have, is skipped, as is a name's second.
      if Setting_Key = Entry_Key (Searches_Section)
        and then Read_Search (Value, Item)
        and then Saved_Searches.Index_Of (Settings, To_String (Item.Name)) = 0
      then
         Settings.Searches.Append (Item);
      end if;
   end Parse_Searches_Line;
