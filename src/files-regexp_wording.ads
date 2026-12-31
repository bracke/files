--  The words of guikit's regexp helper: files' messages for its keys.
package Files.Regexp_Wording is

   --  The localized text for a key of the helper, with up to two named values
   --  filled in; "" names none.
   --
   --  @param Key The helper's key (regexp.*, or palette.close).
   --  @param First The first value's name in the message.
   --  @param First_Value The first value.
   --  @param Second The second value's name in the message.
   --  @param Second_Value The second value.
   --  @return The text in the interface's language.
   function Text
     (Key          : String;
      First        : String := "";
      First_Value  : String := "";
      Second       : String := "";
      Second_Value : String := "")
      return String;

end Files.Regexp_Wording;
