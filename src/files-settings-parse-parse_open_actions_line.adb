with Files.Settings.Action_Tokens;
separate (Files.Settings.Parse)
   procedure Parse_Open_Actions_Line
     (Key, Setting_Key, Value, Raw_Value : String; Err : out Unbounded_String)
   is
      pragma Unreferenced (Setting_Key, Value);
      Action : constant Open_Action := Parse_Action (Raw_Value);
   begin
      Err := Null_Unbounded_String;
      if not Action_Tokens.Open_Action_Token_Is_Valid (Key)
        or else To_String (Action.Executable) = ""
        or else Open_Actions.Has_Unsafe_Placeholder_Usage (Action)
        or else not Action_Text_Is_Serializable (Action)
      then
         Err := To_Unbounded_String ("error.settings.invalid_open_action");
         return;
      end if;
      Add_Open_Action (Settings, Key, Action);
   end Parse_Open_Actions_Line;
