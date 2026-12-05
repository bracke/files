separate (Files.Settings.Drafts)
   function Apply_Draft
     (Settings : Settings_Model;
      Draft    : Settings_Draft)
      return Settings_Parse_Result
   is
      Parsed : constant Settings_Parse_Result := Validate_Draft (Draft);
      Result : Settings_Model := Settings;
      Rows   : constant Settings_Draft := With_Pending_Rows (Draft);
   begin
      if not Parsed.Success then
         return
           (Success   => False,
            Settings  => Settings,
            Error_Key => Parsed.Error_Key);
      end if;

      --  The pane-edited scalar settings come from the parsed draft; every other
      --  scalar (window size, info pane, column order and widths) and the
      --  favorites, recent items and labels keep their live values, since
      --  Result starts as a copy of Settings. Each value travels as its
      --  canonical text, which Set_Scalar always accepts.
      for Setting in Scalar_Setting loop
         if Is_Pane_Setting (Setting) then
            declare
               Error : Unbounded_String;
            begin
               Set_Scalar (Result, Setting, Scalar_Text (Parsed.Settings, Setting), Error);
               if Length (Error) > 0 then
                  return
                    (Success   => False,
                     Settings  => Settings,
                     Error_Key => Error);
               end if;
            end;
         end if;
      end loop;

      Result.Extension_Filetypes.Clear;
      Result.Icon_Mappings.Clear;
      Result.Open_Actions.Clear;
      for Kind in Mapping_Kind loop
         declare
            Editor : Mapping_Editor renames Rows.Mappings (Kind);
         begin
            for Index in 1 .. Natural (Editor.Keys.Length) loop
               if not Blank_Row (Editor.Keys, Editor.Values, Index) then
                  declare
                     Key   : constant String := To_String (Editor.Keys.Element (Index));
                     Value : constant String := To_String (Editor.Values.Element (Index));
                  begin
                     case Kind is
                        when Filetype_Mapping =>
                           Add_Extension_Mapping (Result, Key, Value);
                        when Icon_Mapping =>
                           Add_Icon_Mapping (Result, Key, Value);
                        when Open_Action_Mapping =>
                           Add_Open_Action (Result, Key, Parse_Action (Value));
                     end case;
                  end;
               end if;
            end loop;
         end;
      end loop;

      Result.Shortcut_Overrides := Draft.Shortcut_Overrides;
      return
        (Success   => True,
         Settings  => Result,
         Error_Key => Null_Unbounded_String);
   end Apply_Draft;
