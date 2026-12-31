with Ada.Strings.Unbounded;

with Files.Localization;

package body Files.Regexp_Wording is

   function Text
     (Key          : String;
      First        : String := "";
      First_Value  : String := "";
      Second       : String := "";
      Second_Value : String := "")
      return String
   is
      use Ada.Strings.Unbounded;
   begin
      --  The close button says what every other of files' does.
      if Key = "palette.close" then
         return Files.Localization.Text ("command.action.close");
      elsif First = "" then
         return Files.Localization.Text (Key);
      elsif Second = "" then
         return Files.Localization.Text (Key, First, First_Value);
      else
         return Files.Localization.Text
           (Key,
            Files.Localization.Argument_List'
              [(To_Unbounded_String (First), To_Unbounded_String (First_Value)),
               (To_Unbounded_String (Second), To_Unbounded_String (Second_Value))]);
      end if;
   end Text;

end Files.Regexp_Wording;
