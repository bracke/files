with Files.Localization;
with Guikit.Input.Shortcut_Names;

separate (Files.Commands)
   --  guikit's wording, which archive shares, in this catalogue's words.
   function Shortcut_Display_Text
     (Value : Shortcut)
      return String
   is
      function Word (Catalogue_Key : String) return String is (Files.Localization.Text (Catalogue_Key));
   begin
      if not Value.Present then
         return "";
      end if;
      return Guikit.Input.Shortcut_Names.Display_Text (Value.Key, Value.Modifiers, Word'Access);
   end Shortcut_Display_Text;
