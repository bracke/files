with Ada.Containers.Indefinite_Hashed_Maps;
separate (Files.Settings)
   function To_Text
     (Settings : Settings_Model)
      return String
   is
      --  The record defaults the omitted-when-unchanged settings compare with.
      use type Files.Preference_Types.Color_Label;
      Record_Defaults : constant Settings_Model := (others => <>);
      Result : Unbounded_String := Null_Unbounded_String;

      procedure Append_Line (Text : String := "") is
      begin
         Append (Result, Text);
         Append (Result, ASCII.LF);
      end Append_Line;

      --  A mapping section: its header, then one "key = value" line per
      --  entry in ascending key order, the value as Value_Text writes it.
      generic
         with package Maps is new Ada.Containers.Indefinite_Hashed_Maps (Key_Type => String, others => <>);
         with function Value_Text (Value : Maps.Element_Type) return String;
      procedure Append_Map (Section : Named_Section; Map : Maps.Map);

      procedure Append_Map (Section : Named_Section; Map : Maps.Map) is
         Keys : String_Vectors.Vector;
      begin
         Append_Line (Section_Header (Section));
         for Cursor in Map.Iterate loop
            Keys.Append (To_Unbounded_String (Maps.Key (Cursor)));
         end loop;
         Sort (Keys);
         for Key of Keys loop
            Append_Line (To_String (Key) & " = " & Value_Text (Map.Element (To_String (Key))));
         end loop;
      end Append_Map;

      procedure Append_Token_Map is new Append_Map (String_Maps, Action_Token_Text);
      procedure Append_Action_Map is new Append_Map (Action_Maps, Action_Text);
   begin
      Append_Line (Section_Header (Settings_Section_Name));
      for Setting in Scalar_Setting loop
         declare
            Value : constant String := Scalar_Text (Settings, Setting);
         begin
            --  Settings that are written only when changed (column order and
            --  widths, window size) stay out of untouched files.
            if not Scalar_Table (Setting).Omit_Default
              or else Value /= Scalar_Text (Record_Defaults, Setting)
            then
               Append_Line (Scalar_Line (Setting, Value));
            end if;
         end;
      end loop;
      Append_Line;

      Append_Token_Map (Filetypes_Section, Settings.Extension_Filetypes);
      Append_Line;
      Append_Token_Map (Icons_Section, Settings.Icon_Mappings);
      Append_Line;
      Append_Action_Map (Open_Actions_Section, Settings.Open_Actions);

      if not Settings.Paths.Favorites.Is_Empty then
         Append_Line;
         Append_Line (Section_Header (Bookmarks_Section));
         for Path of Settings.Paths.Favorites loop
            --  Write the path in a quoted value position so paths containing
            --  '=' or starting with '#' (and trailing whitespace) round-trip.
            Append_Line (Entry_Key (Bookmarks_Section) & " = " & Action_Token_Text (To_String (Path)));
         end loop;
      end if;

      if (for some Item of Settings.Paths.Labels => Item.Label /= Files.Preference_Types.No_Label) then
         Append_Line;
         Append_Line (Section_Header (Labels_Section));
         for Entry_Value of Settings.Paths.Labels
           when Entry_Value.Label /= Files.Preference_Types.No_Label
         loop
            --  Encode as "<color>|<path>" in a quoted value position so paths
            --  with '=', '|', or leading '#' (and trailing whitespace) survive
            --  the round-trip. The label token itself is space-free.
            Append_Line
              (Entry_Key (Labels_Section) & " = "
               & Action_Token_Text
                   (Color_Label_Name (Entry_Value.Label)
                    & "|" & To_String (Entry_Value.Path)));
         end loop;
      end if;

      if (for some Item of Settings.Paths.Labels => Length (Item.Note) > 0) then
         Append_Line;
         Append_Line (Section_Header (Notes_Section));
         for Entry_Value of Settings.Paths.Labels when Length (Entry_Value.Note) > 0 loop
            Append_Line
              (Entry_Key (Notes_Section) & " = "
               & Action_Token_Text
                   (Headed_Text (To_String (Entry_Value.Note), To_String (Entry_Value.Path))));
         end loop;
      end if;

      if not Settings.Paths.Recent.Is_Empty then
         Append_Line;
         Append_Line (Section_Header (Recent_Section));
         for Path of Settings.Paths.Recent loop
            --  Write the path in a quoted value position so paths containing
            --  '=' or starting with '#' (and trailing whitespace) round-trip.
            Append_Line (Entry_Key (Recent_Section) & " = " & Action_Token_Text (To_String (Path)));
         end loop;
      end if;

      if not Settings.Shortcut_Overrides.Is_Empty then
         Append_Line;
         Append_Line (Section_Header (Shortcuts_Section));
         for Entry_Value of Settings.Shortcut_Overrides loop
            --  Encode as "<command>|<combo>" in a quoted value position. The
            --  command identifier and shortcut text are both space-free; the
            --  combo may be empty to persist an explicit unbind.
            Append_Line
              (Entry_Key (Shortcuts_Section) & " = "
               & Action_Token_Text
                   (To_String (Entry_Value.Command)
                    & "|" & To_String (Entry_Value.Combo)));
         end loop;
      end if;

      if not Settings.Searches.Is_Empty then
         Append_Line;
         Append_Line (Section_Header (Searches_Section));
         for Item of Settings.Searches loop
            Append_Line (Entry_Key (Searches_Section) & " = " & Action_Token_Text (Search_Text (Item)));
         end loop;
      end if;

      if not Settings.Commands.Is_Empty then
         Append_Line;
         Append_Line (Section_Header (Commands_Section));
         for Item of Settings.Commands loop
            Append_Line
              (Entry_Key (Commands_Section) & " = "
               & Action_Token_Text (Headed_Text (To_String (Item.Name), To_String (Item.Line))));
         end loop;
      end if;

      return To_String (Result);
   end To_Text;
