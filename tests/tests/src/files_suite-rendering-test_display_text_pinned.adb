with Guikit.Localization;
with Ada.Calendar;
with Files.Localization;
with Files.Localization.Testing;
with Files.Rendering.Display_Text;
with Files.Rendering.Display_Text.Testing;
with Files_Suite.Support.Guards;
separate (Files_Suite.Rendering)
   --  What a listing writes for a size, a time, a count and a permission,
   --  pinned word for word in English and German: decimal units in the
   --  number locale's own form, today and yesterday and the weekday, the date
   --  beyond a week, CLDR's wording when its data loaded (it must have) and
   --  the catalog's own when not. The times are built at local wall-clock
   --  hours, so what is shown does not depend on the host's time zone; mid
   --  March 2024 is clear of every daylight-saving change.
   procedure Test_Display_Text_Pinned (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      package DT renames Files.Rendering.Display_Text;
      Environment : Files_Suite.Support.Guards.Environment_Guard;
      Hour        : constant Duration := 3_600.0;
      Now         : constant Ada.Calendar.Time := Ada.Calendar.Time_Of (2024, 3, 14, 15.0 * Hour);
      Today       : constant Ada.Calendar.Time := Ada.Calendar.Time_Of (2024, 3, 14, 9.0 * Hour + 300.0);
      Yesterday   : constant Ada.Calendar.Time := Ada.Calendar.Time_Of (2024, 3, 13, 9.0 * Hour + 300.0);
      Monday      : constant Ada.Calendar.Time := Ada.Calendar.Time_Of (2024, 3, 11, 9.0 * Hour + 300.0);
      Week_Ago    : constant Ada.Calendar.Time := Ada.Calendar.Time_Of (2024, 3, 6, 9.0 * Hour + 300.0);
      --  U+202F NARROW NO-BREAK SPACE, in UTF-8.
      Narrow      : constant String :=
        Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#AF#);

      procedure Use_Locale (Name : String) is
      begin
         Ada.Environment_Variables.Set ("LC_ALL", Name);
         Files.Localization.Testing.Reread_Locale_Environment;
      end Use_Locale;
   begin
      Files_Suite.Support.Guards.Save (Environment, "LC_ALL");
      Files_Suite.Support.Guards.Save (Environment, "LC_NUMERIC");
      Files_Suite.Support.Guards.Save (Environment, "LC_TIME");
      Files_Suite.Support.Guards.Save (Environment, "LC_MESSAGES");
      Files_Suite.Support.Guards.Save (Environment, "LANG");

      Assert
        (Guikit.Localization.Humanize_Available, "the CLDR data humanize reads loads (else every size falls back)");

      Use_Locale ("en_US.UTF-8");
      --  CLDR sets a 12-hour clock's AM apart by a narrow no-break space.
      Files_Suite.Support.Assert_Equal (DT.Size_Text (1_500_000), "1.5 MB", "English size, decimal units");
      Files_Suite.Support.Assert_Equal (DT.Size_Text (999), "999 bytes", "English size below a kilobyte");
      Files_Suite.Support.Assert_Equal (DT.Grouped_Natural_Text (1_234_567), "1,234,567", "English grouping");
      Files_Suite.Support.Assert_Equal (DT.Digits_Text (1_920), "1920", "English digits, ungrouped");
      Files_Suite.Support.Assert_Equal (DT.Weekday_Key (Today), "time.weekday.thursday", "14 March 2024");
      Files_Suite.Support.Assert_Equal (DT.Weekday_Key (Monday), "time.weekday.monday", "11 March 2024");
      Files_Suite.Support.Assert_Equal
        (DT.Humanized_Time_Text (Today, Now), "today 9:05" & Narrow & "AM", "English today");
      Files_Suite.Support.Assert_Equal
        (DT.Humanized_Time_Text (Yesterday, Now), "yesterday 9:05" & Narrow & "AM", "English yesterday");
      Files_Suite.Support.Assert_Equal
        (DT.Humanized_Time_Text (Monday, Now), "Monday 9:05" & Narrow & "AM", "English weekday");
      Files_Suite.Support.Assert_Equal (DT.Humanized_Time_Text (Week_Ago, Now), "Mar 6, 2024 9:05" & Narrow & "AM",
         "English beyond a week: the date");
      Files_Suite.Support.Assert_Equal
        (DT.Humanized_Time_Text (Ada.Calendar."-" (Now, 30.0), Now), "Now", "English within a minute");
      Files_Suite.Support.Assert_Equal
        (DT.Testing.Catalog_Relative_Text (Today, Now, "en"), "Today 9:05:00" & Narrow & "AM",
         "English catalog today");
      Files_Suite.Support.Assert_Equal
        (DT.Testing.Catalog_Relative_Text (Yesterday, Now, "en"), "Yesterday 9:05:00" & Narrow & "AM",
         "English catalog yesterday");
      Files_Suite.Support.Assert_Equal
        (DT.Testing.Catalog_Relative_Text (Monday, Now, "en"), "Monday 9:05:00" & Narrow & "AM",
         "English catalog weekday");
      Files_Suite.Support.Assert_Equal
        (DT.Testing.Catalog_Relative_Text (Week_Ago, Now, "en"), DT.Full_Time_Text (Week_Ago),
         "English catalog beyond a week: the full date");
      Files_Suite.Support.Assert_Equal (DT.Permission_Text ("rw-"), "readable" & ASCII.LF & "writable", "stacked");
      Files_Suite.Support.Assert_Equal
        (DT.Permission_Text ("r-x", Inline => True),
         "readable, executable", "inline: the join keeps its space");
      Files_Suite.Support.Assert_Equal (DT.Permission_Text ("---"), "no access", "none");

      Use_Locale ("de_DE.UTF-8");
      Files_Suite.Support.Assert_Equal (DT.Size_Text (1_500_000), "1,5 MB", "German size, decimal comma");
      Files_Suite.Support.Assert_Equal (DT.Grouped_Natural_Text (1_234_567), "1.234.567", "German grouping");
      Files_Suite.Support.Assert_Equal (DT.Size_Text (999), "999 Byte", "German size below a kilobyte");
      Files_Suite.Support.Assert_Equal
        (DT.Humanized_Time_Text (Week_Ago, Now), "06.03.2024 09:05", "German beyond a week: the date");
      Files_Suite.Support.Assert_Equal (DT.Humanized_Time_Text (Today, Now), "heute 09:05", "German today");
      Files_Suite.Support.Assert_Equal (DT.Humanized_Time_Text (Yesterday, Now), "gestern 09:05", "German yesterday");
      Files_Suite.Support.Assert_Equal (DT.Humanized_Time_Text (Monday, Now), "Montag 09:05", "German weekday");
      Files_Suite.Support.Assert_Equal
        (DT.Testing.Catalog_Relative_Text (Yesterday, Now, "de"), "Gestern 09:05:00", "German catalog yesterday");
      Files_Suite.Support.Assert_Equal
        (DT.Permission_Text ("rw-"), "lesbar" & ASCII.LF & "schreibbar", "German permissions");
   end Test_Display_Text_Pinned;
