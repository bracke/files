with Ada.Strings.Fixed;
with Files.Environment;
with Files.Text_Case;
with Hostkit.Host;
with I18N.Locales;

package body Files.Localization.Locales is
   use Ada.Strings.Unbounded;

   function Environment_Locale (Name : String) return String;
   function Environment_Portable_Locale (Name : String) return Boolean;
   function Configured_Category_Locale (Category_Key : String) return String;
   function Native_System_Locale return String;
   function Resolve_System_Locale return String;
   function Portable_Locale (Value : String) return Boolean;

   --  Like the rest of Files.Localization's state, the memos below are
   --  main-thread only.
   --  System_Locale, worked out once: the process never changes its locale
   --  variables, so reading three of them (and allocating each) on every
   --  Text call was pure cost. Reread_Locale_Environment forgets it, for a
   --  caller that does change them (a test switching LC_ALL).
   Locale_Memo_Valid       : Boolean := False;
   Locale_Memo_Value       : Unbounded_String;

   --  The glibc modifiers that name a script, and the subtag each names.
   type Script_Modifier is record
      Modifier : String (1 .. 10);
      Length   : Positive;
      Script   : String (1 .. 4);
   end record;

   Script_Modifiers : constant array (Positive range <>) of Script_Modifier :=
     [("latin     ", 5, "Latn"),
      ("cyrillic  ", 8, "Cyrl"),
      ("devanagari", 10, "Deva")];

   --  The script subtag a glibc locale modifier names (@latin is Latn), or "".
   function Script_Of_Modifier (Modifier : String) return String is
   begin
      for Entry_Of of Script_Modifiers loop
         if Entry_Of.Modifier (1 .. Entry_Of.Length) = Modifier then
            return Entry_Of.Script;
         end if;
      end loop;
      return "";
   end Script_Of_Modifier;

   function Modifier_Of_Script (Script : String) return String is
   begin
      for Entry_Of of Script_Modifiers loop
         if Entry_Of.Script = Script then
            return Entry_Of.Modifier (1 .. Entry_Of.Length);
         end if;
      end loop;
      return "";
   end Modifier_Of_Script;

   function Posix_Locale_Of (Tag : String) return String is
      Language : Unbounded_String;
      Country  : Unbounded_String;
      Modifier : Unbounded_String;
      First    : Positive := Tag'First;
      Part     : Natural := 0;
   begin
      for Index in Tag'First .. Tag'Last + 1 loop
         if Index > Tag'Last or else Tag (Index) in '-' | '_' then
            declare
               Subtag : constant String := Tag (First .. Index - 1);
            begin
               Part := Part + 1;
               if Part = 1 then
                  Language := To_Unbounded_String (Subtag);
               elsif Subtag'Length = 4 then
                  --  A script.
                  Modifier := To_Unbounded_String (Modifier_Of_Script (Subtag));
               elsif Subtag'Length in 2 | 3 and then Country = "" then
                  --  A region: a country code, or an area number.
                  Country := To_Unbounded_String (Subtag);
               elsif Is_Kept_Variant (Files.Text_Case.To_Lower_Ascii (Subtag)) then
                  --  The one variant Normalize_Locale keeps (ca_ES@valencia
                  --  becomes ca-ES-valencia): back to its POSIX modifier.
                  Modifier := To_Unbounded_String (Files.Text_Case.To_Lower_Ascii (Subtag));
               end if;
            end;
            First := Index + 1;
         end if;
      end loop;
      return To_String (Language)
        & (if Country = "" then "" else "_" & To_String (Country))
        & (if Modifier = "" then "" else "@" & To_String (Modifier));
   end Posix_Locale_Of;

   function Normalize_Locale (Value : String) return String is
      Raw  : constant String := Ada.Strings.Fixed.Trim (Value, Ada.Strings.Both);
      Last : Natural := Raw'Last;

      --  The @modifier (sr_RS.UTF-8@latin), lower case, or "".
      function Modifier return String is
      begin
         for At_Sign in Raw'Range loop
            if Raw (At_Sign) = '@' then
               for Index in At_Sign + 1 .. Raw'Last loop
                  if Raw (Index) = '.' then
                     return Files.Text_Case.To_Lower_Ascii (Raw (At_Sign + 1 .. Index - 1));
                  end if;
               end loop;
               return Files.Text_Case.To_Lower_Ascii (Raw (At_Sign + 1 .. Raw'Last));
            end if;
         end loop;
         return "";
      end Modifier;

      --  The script subtag a well-known glibc modifier names, or "".
      function Modifier_Script return String is (Script_Of_Modifier (Modifier));

      --  The variant subtag a well-known glibc modifier names, or "".
      function Modifier_Variant return String is
        (if Is_Kept_Variant (Modifier) then Modifier else "");

      --  A name that can only be a locale's: subtags of ASCII letters and
      --  digits, none empty, separated by '_' or '-'.
      function Well_Formed (Base : String) return Boolean is
        (Base'Length > 0
         and then Base (Base'First) not in '_' | '-'
         and then Base (Base'Last) not in '_' | '-'
         and then (for all Index in Base'Range =>
                     Base (Index) in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9'
                     or else (Base (Index) in '_' | '-'
                              and then Index < Base'Last
                              and then Base (Index + 1) not in '_' | '-')));
   begin
      --  The normalized value is retained and is also embedded in a locale
      --  catalog pathname. Keep it a small locale identifier, never an
      --  attacker-controlled path or an unbounded cache key.
      if Raw'Length = 0 or else Raw'Length > 64 then
         return "en";
      end if;

      --  The codeset (.UTF-8) and the modifier (@latin) are no subtags.
      for Index in Raw'Range loop
         if Raw (Index) = '.' or else Raw (Index) = '@' then
            Last := Index - 1;
            exit;
         end if;
      end loop;

      declare
         Base : constant String := Raw (Raw'First .. Last);
      begin
         if Base = "C" or else Base = "POSIX" or else not Well_Formed (Base) then
            return "en";
         end if;

         declare
            --  I18N's canonical form: hyphens, BCP 47 casing, CLDR's language
            --  aliases (iw is he, sh is sr-Latn).
            Canonical : constant String := I18N.Locales.Canonicalize (Base);
            Language  : constant Natural :=
              (if Ada.Strings.Fixed.Index (Canonical, "-") = 0 then Canonical'Last
               else Ada.Strings.Fixed.Index (Canonical, "-") - 1);
            Rest      : constant String := Canonical (Language + 1 .. Canonical'Last);
            --  Whether the subtag after the language is a script (Latn).
            Has_Script : constant Boolean :=
              Rest'Length >= 5
              and then (Rest'Length = 5 or else Rest (Rest'First + 5) = '-')
              and then (for all C of Rest (Rest'First + 1 .. Rest'First + 4) => C in 'A' .. 'Z' | 'a' .. 'z');
            --  A modifier naming a script or a variant is kept, as the
            --  catalogs spell it (sr_RS@latin is sr-Latn-RS, ca_ES@valencia
            --  ca-ES-valencia); the others (euro, say) say nothing a catalog
            --  differs by.
            Script  : constant String :=
              (if Has_Script or else Modifier_Script = "" then "" else "-" & Modifier_Script);
            Variant : constant String := (if Modifier_Variant = "" then "" else "-" & Modifier_Variant);
         begin
            return Canonical (Canonical'First .. Language) & Script & Rest & Variant;
         end;
      end;
   end Normalize_Locale;

   function System_Locale return String is
   begin
      if not Locale_Memo_Valid then
         Locale_Memo_Value := To_Unbounded_String (Resolve_System_Locale);
         Locale_Memo_Valid := True;
      end if;
      return To_String (Locale_Memo_Value);
   end System_Locale;

   function Resolve_System_Locale return String is
      --  System_Locale's answer worked out afresh from the environment.
      Variable : constant String := Files.Environment.Message_Locale;
   begin
      if Variable /= "" then
         return Normalize_Locale (Variable);
      end if;

      declare
         Native : constant String := Native_System_Locale;
      begin
         if Native /= "" then
            return Native;
         end if;
      end;

      return "en";
   end Resolve_System_Locale;

   --  The date or the number category's locale, worked out once: it is
   --  asked per formatted date or size, and where the variables do not decide
   --  it the desktop's configuration files are read. Reread_Locale_Environment
   --  forgets it.
   type Locale_Category is (Time_Category, Number_Category);

   type Category_Memo is record
      Valid : Boolean := False;
      Value : Unbounded_String;
   end record;

   Category_Memos : array (Locale_Category) of Category_Memo;

   function System_Category_Locale (Category : Locale_Category) return String is
      Category_Key : constant String :=
        (case Category is
            when Time_Category   => "LC_TIME",
            when Number_Category => "LC_NUMERIC");
      Memo         : Category_Memo renames Category_Memos (Category);

      --  The variables decide by the precedence messages follow too
      --  (Files.Environment.Locale_Variable), with one difference kept on
      --  purpose: a portable LANG (C, POSIX) says nothing about dates and
      --  numbers, so the desktop's configured formats come before it. The
      --  message locale takes such a LANG as English.
      function Resolve return String is
         Decider : constant String := Files.Environment.Locale_Variable (Category_Key);
         Value   : constant String := (if Decider = "" then "" else Environment_Locale (Decider));
         Lang    : constant String := (if Decider = "LANG" then Value else "");
      begin
         if Value /= "" and then not (Decider = "LANG" and then Environment_Portable_Locale ("LANG")) then
            return Value;
         end if;

         declare
            Config : constant String := Configured_Category_Locale (Category_Key);
         begin
            if Config /= "" then
               return Config;
            elsif Lang /= "" then
               return Lang;
            end if;
         end;

         declare
            Native : constant String := Native_System_Locale;
         begin
            if Native /= "" then
               return Native;
            end if;
         end;

         return "en";
      end Resolve;
   begin
      if not Memo.Valid then
         Memo := (Valid => True, Value => To_Unbounded_String (Resolve));
      end if;
      return To_String (Memo.Value);
   end System_Category_Locale;

   procedure Reread_Locale_Environment is
   begin
      Locale_Memo_Valid := False;
      Category_Memos := [others => (Valid => False, Value => Null_Unbounded_String)];
   end Reread_Locale_Environment;

   function System_Time_Locale return String is (System_Category_Locale (Time_Category));

   function System_Number_Locale return String is (System_Category_Locale (Number_Category));

   function Environment_Locale (Name : String) return String is
   begin
      declare
         Value : constant String :=
           Ada.Strings.Fixed.Trim (Files.Environment.Value (Name), Ada.Strings.Both);
      begin
         if Value'Length = 0 then
            return "";
         end if;

         return Normalize_Locale (Value);
      end;
   end Environment_Locale;

   function Environment_Portable_Locale (Name : String) return Boolean is
   begin
      return Files.Environment.Is_Set (Name)
        and then Portable_Locale (Files.Environment.Value (Name));
   end Environment_Portable_Locale;

   function Native_System_Locale return String is
      --  One question for every host: Hostkit reads the Windows and macOS
      --  settings and answers "" on POSIX, where the locale lives in the
      --  environment that the callers below read.
      Raw : constant String := Hostkit.Host.Native_Locale;
   begin
      if Raw = "" then
         return "";
      end if;

      return Normalize_Locale (Raw);
   end Native_System_Locale;

   function Configured_Category_Locale (Category_Key : String) return String is
      --  Where the desktop keeps its formats is the host's to know
      --  (Hostkit.Host.Configured_Format_Locale); normalising is files'.
      Value : constant String :=
        Hostkit.Host.Configured_Format_Locale
          ((if Category_Key = "LC_TIME" then Hostkit.Host.Time_Formats else Hostkit.Host.Number_Formats),
           Files.Environment.Value ("HOME"));
   begin
      return (if Value = "" then "" else Normalize_Locale (Value));
   end Configured_Category_Locale;

   function Portable_Locale (Value : String) return Boolean is
      Raw  : constant String := Ada.Strings.Fixed.Trim (Value, Ada.Strings.Both);
      Last : Natural := Raw'Last;
   begin
      if Raw'Length = 0 then
         return True;
      end if;

      for Index in Raw'Range loop
         if Raw (Index) = '.' or else Raw (Index) = '@' then
            Last := Index - 1;
            exit;
         end if;
      end loop;

      if Last < Raw'First then
         return True;
      end if;

      declare
         Base : constant String := Raw (Raw'First .. Last);
      begin
         return Base = "C" or else Base = "POSIX";
      end;
   end Portable_Locale;

end Files.Localization.Locales;
