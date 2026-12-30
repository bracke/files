with Files.Preference_Types;

--  The colour labels' names, as they are shown and as a filter's label: term
--  asks for them.
package Files.Label_Names is

   --  @param Label A label.
   --  @return The catalog key of its name.
   function Name_Key (Label : Files.Preference_Types.Color_Label) return String;

   --  The label a word names, by its English name or the one shown,
   --  whatever its case.
   --
   --  @param Word What was typed.
   --  @return The label; No_Label when the word names none.
   function Named (Word : String) return Files.Preference_Types.Color_Label;

end Files.Label_Names;
