with Ada.Characters.Latin_1;
with Ada.Strings.Unbounded;
with AUnit.Assertions;

package body Files_Suite.Support.Full_Settings is

   use Ada.Strings.Unbounded;

   LF : constant Character := Ada.Characters.Latin_1.LF;

   --  Base's text followed by Count entries of Kind in a section of their
   --  own (a section named again goes on adding to it).
   function Text_Of
     (Base   : Files.Settings.Settings_Model;
      Kind   : Entry_Kind;
      Count  : Natural;
      Prefix : String) return String
   is
      Result : Unbounded_String := To_Unbounded_String (Files.Settings.To_Text (Base));
   begin
      Append (Result, LF & (case Kind is when Gray_Labels => "[labels]", when Favorites => "[bookmarks]") & LF);
      for N in 1 .. Count loop
         --  Quoted: the number's image starts with a blank.
         case Kind is
            when Gray_Labels =>
               Append (Result, "label = ""gray|" & Prefix & N'Image & """" & LF);
            when Favorites =>
               Append (Result, "bookmark = """ & Prefix & N'Image & """" & LF);
         end case;
      end loop;
      return To_String (Result);
   end Text_Of;

   --  Whether the settings with Count entries load as a save writes them:
   --  their own text (To_Text) parses, not only the text built here, which
   --  names a section Base may already hold and so runs a few bytes longer.
   function Loads
     (Base   : Files.Settings.Settings_Model;
      Kind   : Entry_Kind;
      Count  : Natural;
      Prefix : String) return Boolean
   is
      Parsed : constant Files.Settings.Settings_Parse_Result :=
        Files.Settings.Parse (Text_Of (Base, Kind, Count, Prefix));
   begin
      return Parsed.Success and then Files.Settings.Parse (Files.Settings.To_Text (Parsed.Settings)).Success;
   end Loads;

   function With_Entries
     (Base   : Files.Settings.Settings_Model;
      Kind   : Entry_Kind;
      Count  : Natural;
      Prefix : String) return Files.Settings.Settings_Model
   is
      Parsed : constant Files.Settings.Settings_Parse_Result :=
        Files.Settings.Parse (Text_Of (Base, Kind, Count, Prefix));
   begin
      AUnit.Assertions.Assert
        (Parsed.Success, "settings with" & Count'Image & " entries load: " & To_String (Parsed.Error_Key));
      AUnit.Assertions.Assert
        (Files.Settings.Parse (Files.Settings.To_Text (Parsed.Settings)).Success,
         "settings with" & Count'Image & " entries load as a save writes them");
      return Parsed.Settings;
   end With_Entries;

   function Most_Entries
     (Base   : Files.Settings.Settings_Model;
      Kind   : Entry_Kind;
      Prefix : String) return Natural
   is
      --  Loads (Low) and not Loads (High), throughout.
      Low  : Natural := 0;
      High : Natural := 100_000;
   begin
      AUnit.Assertions.Assert (Loads (Base, Kind, Low, Prefix), "the settings load before any entry is added");
      AUnit.Assertions.Assert (not Loads (Base, Kind, High, Prefix), "the settings file has an entry bound");
      while High - Low > 1 loop
         declare
            Middle : constant Natural := Low + (High - Low) / 2;
         begin
            if Loads (Base, Kind, Middle, Prefix) then
               Low := Middle;
            else
               High := Middle;
            end if;
         end;
      end loop;
      return Low;
   end Most_Entries;

   function Full
     (Base   : Files.Settings.Settings_Model;
      Kind   : Entry_Kind;
      Prefix : String) return Files.Settings.Settings_Model
   is
      Most : constant Natural := Most_Entries (Base, Kind, Prefix);
   begin
      --  Full whatever Base holds: one more entry, as a save writes it,
      --  does not load.
      AUnit.Assertions.Assert
        (not Loads (Base, Kind, Most + 1, Prefix), "one more entry than the full settings hold does not load");
      return With_Entries (Base, Kind, Most, Prefix);
   end Full;

end Files_Suite.Support.Full_Settings;
