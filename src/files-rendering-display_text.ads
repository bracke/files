with Ada.Calendar;
with Guikit.Display_Text;

--  The words and numbers the views show for a time, a size and a set of
--  permissions, in the user's locale. Times, sizes and numbers are guikit's
--  (Guikit.Display_Text, shared with files' sibling applications, over files'
--  catalogs through Files.Localization); the permission words are files'
--  own. Used from the render only: the date bundle is cached unguarded.
package Files.Rendering.Display_Text is

   --  @param Value The time.
   --  @param Locale A locale, or "" for the date locale.
   --  @return Its clock time ("14:30:05", "2:30:05 PM").
   function Clock_Time_Text (Value : Ada.Calendar.Time; Locale : String := "") return String
     renames Guikit.Display_Text.Clock_Time_Text;

   --  @param Value The time.
   --  @param Locale A locale, or "" for the date locale.
   --  @return Its full date and time; "" for a time the calendar cannot
   --    split at its local offset (the edge of Ada.Calendar's range).
   function Full_Time_Text (Value : Ada.Calendar.Time; Locale : String := "") return String
     renames Guikit.Display_Text.Full_Time_Text;

   --  @param Value The time.
   --  @return The localization key of its weekday.
   function Weekday_Key (Value : Ada.Calendar.Time) return String renames Guikit.Display_Text.Weekday_Key;

   --  A time as a listing shows it: today or yesterday and the clock time,
   --  the weekday within a week, the date beyond it.
   --
   --  @param Value The time to show.
   --  @param Now The present.
   --  @param Locale A locale, or "" for the date locale.
   --  @return Its text.
   function Humanized_Time_Text
     (Value  : Ada.Calendar.Time;
      Now    : Ada.Calendar.Time;
      Locale : String := "")
      return String renames Guikit.Display_Text.Humanized_Time_Text;

   --  @param Value A number.
   --  @param Locale A locale, or "" for the number locale.
   --  @return It with the locale's digit grouping ("12,345").
   function Grouped_Integer_Text (Value : Long_Long_Integer; Locale : String := "") return String
     renames Guikit.Display_Text.Grouped_Integer_Text;

   --  @param Value A count.
   --  @param Locale A locale, or "" for the number locale.
   --  @return It with the locale's digit grouping (12.345, not 12345), as
   --    sizes and paste-progress counts are shown.
   function Grouped_Natural_Text (Value : Natural; Locale : String := "") return String
     renames Guikit.Display_Text.Grouped_Natural_Text;

   --  A whole number in the number locale's digits, ungrouped: a measure
   --  such as an image's 1920 pixels, which no locale groups.
   --
   --  @param Value The number.
   --  @param Locale A locale, or "" for the number locale.
   --  @return Its digits as the locale writes them (Arabic-Indic in Arabic).
   function Digits_Text (Value : Natural; Locale : String := "") return String
     renames Guikit.Display_Text.Digits_Text;

   --  @param Value A byte count.
   --  @param Locale A locale, or "" for the number locale.
   --  @return It as a size ("1.2 MB").
   function Size_Text (Value : Long_Long_Integer; Locale : String := "") return String
     renames Guikit.Display_Text.Size_Text;

   --  @param Permissions "rwx"-style text for one class.
   --  @param Inline True to join the parts on one line.
   --  @return The readable, writable and executable words, or "none".
   function Permission_Text (Permissions : String; Inline : Boolean := False) return String;

private

   --  How many calendar days before Now's Value falls: 0 today, 1 yesterday,
   --  negative in the future, counted from local midnights so a 23- or
   --  25-hour day still counts as one.
   --
   --  @param Value The earlier time.
   --  @param Now The present.
   --  @return The number of calendar days.
   function Calendar_Days_Ago (Value, Now : Ada.Calendar.Time) return Integer is
     (Guikit.Display_Text.Days_Between (Value, Now));

   --  A time a minute or more from Now in the catalog's own words, as
   --  Humanized_Time_Text writes it without the CLDR data: today or
   --  yesterday and the clock time, the weekday within a week, the full
   --  date beyond it.
   --
   --  @param Value The time to show.
   --  @param Now The present.
   --  @param Locale The locale whose catalog words it uses.
   --  @return Its text.
   function Catalog_Relative_Text
     (Value  : Ada.Calendar.Time;
      Now    : Ada.Calendar.Time;
      Locale : String)
      return String renames Guikit.Display_Text.Catalogue_Relative_Text;

end Files.Rendering.Display_Text;
