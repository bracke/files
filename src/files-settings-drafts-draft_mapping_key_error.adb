with Files.Settings.Action_Tokens;
separate (Files.Settings.Drafts)
   function Draft_Mapping_Key_Error
     (Draft : Settings_Draft)
      return String
   is
      --  Whether Key, as typed, is a key a mapping of Kind can hold.
      function Key_Is_Valid (Kind : Mapping_Kind; Key : UString) return Boolean is
        (case Kind is
            when Filetype_Mapping | Icon_Mapping => Mapping_Key_Is_Valid (Draft_Mapping_Key_Text (Kind, Key)),
            when Open_Action_Mapping => Action_Tokens.Open_Action_Token_Is_Valid (To_String (Key)));
   begin
      for Kind in Mapping_Kind loop
         declare
            Editor : Mapping_Editor renames Draft.Mappings (Kind);
         begin
            if (Length (Editor.Key) > 0 or else Length (Editor.Value) > 0)
              and then not Key_Is_Valid (Kind, Editor.Key)
            then
               return Mapping_Error_Key (Kind);
            end if;

            for Index in 1 .. Natural (Editor.Keys.Length) loop
               if not Blank_Row (Editor.Keys, Editor.Values, Index)
                 and then not Key_Is_Valid (Kind, Editor.Keys.Element (Index))
               then
                  return Mapping_Error_Key (Kind);
               end if;
            end loop;
         end;
      end loop;
      return "";
   end Draft_Mapping_Key_Error;
