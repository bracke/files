with Files.Settings.Own_Commands;
separate (Files.Settings.Parse)
   procedure Parse_Commands_Line
     (Key, Setting_Key, Value, Raw_Value : String; Err : out Unbounded_String)
   is
      pragma Unreferenced (Key, Raw_Value);
      Item : Own_Command;
   begin
      Err := Null_Unbounded_String;
      --  One that is no command is left out, as a note is.
      if Setting_Key = Entry_Key (Commands_Section) and then Read_Headed (Value, Item.Name, Item.Line) then
         Own_Commands.Keep (Settings, Item);
      end if;
   end Parse_Commands_Line;
