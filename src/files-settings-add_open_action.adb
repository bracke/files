with Files.Settings.Action_Tokens;
with Files.Settings.Open_Actions;
separate (Files.Settings)
   procedure Add_Open_Action
     (Settings : in out Settings_Model;
      Token    : String;
      Action   : Open_Action)
   is
      Key : constant String := Action_Tokens.Normalize_Action_Token (Token);
      Clean_Action : Open_Action := Action;
   begin
      if not Action_Tokens.Open_Action_Token_Is_Valid (Token)
        or else Trim (To_String (Action.Executable)) = ""
        or else Open_Actions.Has_Unsafe_Placeholder_Usage (Action)
        or else not Action_Text_Is_Serializable (Action)
      then
         return;
      end if;

      Clean_Action.Executable := To_Unbounded_String (Trim (To_String (Action.Executable)));

      if Settings.Open_Actions.Contains (Key) then
         Settings.Open_Actions.Replace (Key, Clean_Action);
      else
         Settings.Open_Actions.Insert (Key, Clean_Action);
      end if;
   end Add_Open_Action;
