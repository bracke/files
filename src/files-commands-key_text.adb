with Guikit.Input.Shortcut_Names;

separate (Files.Commands)
   --  guikit's token for the key, which every app shares; the comma alone is
   --  stored as its sign, as shortcuts saved before the tokens were shared are.
   function Key_Text
     (Key : Guikit.Input.Key_Code)
      return String is
   begin
      if Key = Guikit.Input.Key_Comma then
         return ",";
      end if;
      return Guikit.Input.Shortcut_Names.Key_Token (Key);
   end Key_Text;
