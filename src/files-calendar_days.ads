with Ada.Calendar;
with Guikit.Display_Text;

--  Local calendar days: what the bands, the day the model bands by and the
--  dates shown count in. Apart from Files.Timing, whose timers the folder
--  watch's small program uses too: guikit's day rules bring its display
--  texts, the translation catalogs' whole family with them.
package Files.Calendar_Days is

   --  Local calendar days. A day is 23 or 25 hours long across a
   --  daylight-saving change, so none of these steps by 86,400 seconds from
   --  a midnight: each snaps to the midnight that starts a local day
   --  (guikit's, which counts the days between two times too:
   --  Guikit.Display_Text.Days_Between).
   --
   --  @param Value A time.
   --  @return Midnight starting Value's local day.
   function Day_Start (Value : Ada.Calendar.Time) return Ada.Calendar.Time renames Guikit.Display_Text.Day_Start;

   --  @param Day A local midnight (Day_Start).
   --  @param Days How many calendar days back.
   --  @return The midnight starting the day Days calendar days before Day's.
   function Days_Before (Day : Ada.Calendar.Time; Days : Natural) return Ada.Calendar.Time;

   --  @param Day A local midnight (Day_Start).
   --  @return The midnight starting the next calendar day.
   function Next_Day_Start (Day : Ada.Calendar.Time) return Ada.Calendar.Time;

end Files.Calendar_Days;
