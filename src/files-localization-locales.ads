--  Which locale this process speaks: the message, date and number locales
--  worked out from the environment (LC_ALL, LC_MESSAGES, LC_TIME,
--  LC_NUMERIC, LANG), the desktop's configured formats and the host's own
--  setting, each remembered once; and the spelling rules between a POSIX
--  locale name and the catalog's tag. Files.Localization's catalogs and
--  text lookup ask it; the parent's public locale functions rename these.
private package Files.Localization.Locales is

   --  @return The message locale, normalized (en when nothing decides).
   function System_Locale return String;

   --  @return The date locale, normalized.
   function System_Time_Locale return String;

   --  @return The number locale, normalized.
   function System_Number_Locale return String;

   --  Forget the remembered locales, so the next call reads them again.
   procedure Reread_Locale_Environment;

   --  A catalog locale tag from an operating-system locale name, as the
   --  parent's Normalize_Locale says.
   --
   --  @param Value Locale text such as da_DK.UTF-8.
   --  @return Normalized locale such as da-DK.
   function Normalize_Locale (Value : String) return String;

   --  A catalog tag's POSIX spelling, as the parent's Posix_Locale_Of says.
   --
   --  @param Tag A catalog locale tag.
   --  @return Its POSIX spelling.
   function Posix_Locale_Of (Tag : String) return String;

   --  The glibc modifier a script subtag is written as, as the parent's
   --  Modifier_Of_Script says.
   --
   --  @param Script The script subtag.
   --  @return Its modifier, or "".
   function Modifier_Of_Script (Script : String) return String;

end Files.Localization.Locales;
