package body Files.Calendar_Days is

   --  Snapped from noon of the day wanted, which a 23- or 25-hour day moves
   --  by an hour only, never across midnight.
   function Days_Before (Day : Ada.Calendar.Time; Days : Natural) return Ada.Calendar.Time is
      use type Ada.Calendar.Time;
   begin
      return Day_Start (Day - Duration (Days) * 86_400.0 + 43_200.0);
   end Days_Before;

   --  Thirty-six hours on from a midnight is always the next calendar day.
   function Next_Day_Start (Day : Ada.Calendar.Time) return Ada.Calendar.Time is
      use type Ada.Calendar.Time;
   begin
      return Day_Start (Day + 36.0 * 3600.0);
   end Next_Day_Start;

end Files.Calendar_Days;
