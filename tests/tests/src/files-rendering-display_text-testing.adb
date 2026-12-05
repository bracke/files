package body Files.Rendering.Display_Text.Testing is

   function Calendar_Days_Ago (Value, Now : Ada.Calendar.Time) return Integer renames
     Files.Rendering.Display_Text.Calendar_Days_Ago;

   function Catalog_Relative_Text
     (Value  : Ada.Calendar.Time;
      Now    : Ada.Calendar.Time;
      Locale : String)
      return String renames Files.Rendering.Display_Text.Catalog_Relative_Text;

end Files.Rendering.Display_Text.Testing;
