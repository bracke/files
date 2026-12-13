with Guikit.Locales;
with Guikit.Localization;
private with Messages.Runtime;

--  Default localization facade for files: files' catalogs (share/files.catalog,
--  then share/locales/files-<locale>.catalog as each locale is first used)
--  through guikit's localization (Guikit.Localization, Guikit.Locales), which
--  holds the rules files and its sibling applications share -- which locale
--  the process speaks, the regional, language and English fallback, humanize
--  in the same runtime. This package names files' catalogs to it as it is
--  elaborated and keeps files' names for its calls.
package Files.Localization is
   pragma Elaborate_Body;

   --  Return the process locale inferred from the environment. The answer is
   --  worked out once and remembered (a test rereads it through
   --  Files.Localization.Testing): files never changes its own locale
   --  variables, and the label of every frame asks.
   --
   --  @return Normalized locale from LC_ALL, LC_MESSAGES, or LANG; en when none is usable.
   function System_Locale return String renames Guikit.Locales.System_Locale;

   --  Whether the interface reads right to left: System_Locale is Arabic,
   --  Persian, Urdu, Hebrew, Yiddish or another locale I18N.Locales calls
   --  right to left. The window is then drawn mirrored.
   --
   --  @return True for a right-to-left interface locale.
   function Layout_Is_Right_To_Left return Boolean renames Guikit.Locales.Layout_Is_Right_To_Left;

   --  Return the process date/time locale inferred from the environment.
   --
   --  @return Normalized locale from LC_ALL, LC_TIME, or LANG; en when none is usable.
   function System_Time_Locale return String renames Guikit.Locales.System_Time_Locale;

   --  Render the localized text for Key.
   --
   --  @param Key Stable localization key.
   --  @param Locale Requested locale identifier, or empty to use System_Locale.
   --  @return Localized text when known, otherwise Key.
   function Text
     (Key    : String;
      Locale : String := "")
      return String renames Guikit.Localization.Text;

   --  A named value a message pattern fills in: {Name} in the pattern.
   subtype Argument is Guikit.Localization.Argument;

   --  Named values a message pattern fills in.
   subtype Argument_List is Guikit.Localization.Argument_List;

   --  Key's message pattern with Arguments filled in, in Locale's wording and
   --  punctuation ("{label}: {value}" in English, "{label} : {value}" in
   --  French). A locale without the message takes its language's, then the
   --  default locale's.
   --
   --  @param Key Stable localization key of a message pattern.
   --  @param Arguments The values its placeholders name.
   --  @param Locale Requested locale identifier, or empty to use System_Locale.
   --  @return The rendered message, or Key when it cannot be rendered.
   function Text
     (Key       : String;
      Arguments : Argument_List;
      Locale    : String := "")
      return String renames Guikit.Localization.Text;

   --  "Label: Value" in the locale's punctuation ("Label : Value" in French).
   --
   --  @param Label The label, already localized.
   --  @param Value Its value.
   --  @param Locale Requested locale identifier, or empty to use System_Locale.
   --  @return The pair as the locale writes it.
   function Label_Value
     (Label  : String;
      Value  : String;
      Locale : String := "")
      return String renames Guikit.Localization.Label_Value;

   --  First and Second joined by Key's pattern, "{first}, {second}" in
   --  English: a separator inside a pattern keeps its spaces, which a bare
   --  separator value at a line's end would lose to the catalog's trimming.
   --
   --  @param Key Stable localization key of a two-part join pattern.
   --  @param First The leading part.
   --  @param Second The trailing part.
   --  @param Locale Requested locale identifier, or empty to use System_Locale.
   --  @return The two parts as the locale joins them.
   function Joined
     (Key    : String;
      First  : String;
      Second : String;
      Locale : String := "")
      return String renames Guikit.Localization.Joined;

   --  Text (Key, Arguments) for a pattern with one placeholder.
   --
   --  @param Key Stable localization key of a message pattern.
   --  @param Name The placeholder's name: {Name} in the pattern.
   --  @param Value Its value.
   --  @param Locale Requested locale identifier, or empty to use System_Locale.
   --  @return The rendered message, or Key when it cannot be rendered.
   function Text
     (Key    : String;
      Name   : String;
      Value  : String;
      Locale : String := "")
      return String renames Guikit.Localization.Text;

   --  Key's message rendered with Count as its plural operand, in Locale (the
   --  system locale when empty) -- or "" when neither Locale nor its language
   --  has the message, so that a caller keeps its own wording rather than
   --  borrow another language's.
   --  @param Key Catalog key of a plural message over a "count" argument.
   --  @param Count The count.
   --  @param Locale Locale identifier, or "" for the system locale.
   --  @return The rendered message, or "" as described above.
   function Count_Text
     (Key    : String;
      Count  : Natural;
      Locale : String := "")
      return String renames Guikit.Localization.Count_Text;

   --  A BCP 47 locale tag as POSIX spells a locale, the inverse of
   --  Normalize_Locale: lang_COUNTRY@MODIFIER, as a Desktop Entry's locale
   --  postfix is written (sr-Latn-RS -> sr_RS@latin, zh-Hant-TW -> zh_TW,
   --  ca-ES-valencia -> ca_ES@valencia).
   --
   --  @param Tag A canonical locale tag ("sr-Latn-RS", "de-AT", "fi").
   --  @return Its POSIX spelling ("sr_RS@latin", "de_AT", "fi").
   function Posix_Locale_Of (Tag : String) return String renames Guikit.Locales.Posix_Locale_Of;

   --  Tell i18n where this program's own copy of its data is: share/i18n
   --  under the share folder found from the executable's real path
   --  (Files.Resources). i18n otherwise looks beside the name the program
   --  was started by, which is a bare "files" when started through PATH or
   --  a desktop entry and a symlink's folder when started through one (as a
   --  package's /usr/bin/files is). Call once, before any text is formatted;
   --  without the data numbers, sizes and dates fall back to plain forms.
   procedure Locate_Locale_Data;

private

   --  Normalize an operating-system locale name to the catalog locale form
   --  (Guikit.Locales.Normalize_Locale): sr_RS@latin is sr-Latn-RS.
   --
   --  @param Value Locale text such as da_DK.UTF-8.
   --  @return Normalized locale such as da-DK, or en for empty, C, or POSIX.
   function Normalize_Locale (Value : String) return String renames Guikit.Locales.Normalize_Locale;

   --  Forget the remembered System_Locale, System_Time_Locale and
   --  System_Number_Locale, so the next call reads LC_ALL, LC_MESSAGES,
   --  LC_TIME, LC_NUMERIC, LANG and the desktop's configuration under HOME
   --  again. For a caller that changed them (a test, through Files.Localization.Testing).
   procedure Reread_Locale_Environment renames Guikit.Locales.Reread_Locale_Environment;

   --  Text's answer from Item for an already normalized locale whose
   --  catalogs are loaded: the regional message, else its language's, else
   --  Key (Guikit.Localization.Regional_Text).
   --
   --  @param Item The runtime holding the catalogs.
   --  @param Key The message key.
   --  @param Locale The normalized locale.
   --  @return The rendered text, or Key.
   function Regional_Text
     (Item   : Messages.Runtime.Runtime;
      Key    : String;
      Locale : String)
      return String renames Guikit.Localization.Regional_Text;

   --  Add the locale catalog shard at Path to Item without risking it: one
   --  that does not load is skipped with a trace (Files.Diagnostics), and
   --  Item stays as it was (Guikit.Localization.Load_Locale_Shard).
   --
   --  @param Item The runtime, already holding the base catalog.
   --  @param Path The locale catalog to add.
   --  @return True when the shard was loaded.
   function Load_Locale_Shard
     (Item : in out Messages.Runtime.Runtime;
      Path : String)
      return Boolean renames Guikit.Localization.Load_Locale_Shard;

end Files.Localization;
