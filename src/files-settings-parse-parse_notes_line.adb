separate (Files.Settings.Parse)
   procedure Parse_Notes_Line
     (Key, Setting_Key, Value, Raw_Value : String; Err : out Unbounded_String)
   is
      pragma Unreferenced (Key, Raw_Value);
      Note, Path : UString;
   begin
      Err := Null_Unbounded_String;
      --  One that is no note is left out: a hand-edited file never fails to
      --  load over it.
      if Setting_Key = Entry_Key (Notes_Section) and then Read_Headed (Value, Note, Path) then
         Path_References.Load_Note (Settings, Loader, To_String (Path), To_String (Note));
      end if;
   end Parse_Notes_Line;
