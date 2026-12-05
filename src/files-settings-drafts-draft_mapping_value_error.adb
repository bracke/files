with Files.Path_Checks;
separate (Files.Settings.Drafts)
   function Draft_Mapping_Value_Error
     (Draft : Settings_Draft)
      return String
   is
      --  Whether Value, as typed, is a value a mapping of Kind can hold: an
      --  open action's command is written as typed, so it only has to fit
      --  on one line.
      function Value_Is_Valid (Kind : Mapping_Kind; Value : UString) return Boolean is
        (case Kind is
            when Filetype_Mapping | Icon_Mapping => Mapping_Value_Is_Valid (Trim (To_String (Value))),
            when Open_Action_Mapping =>
               Files.Path_Checks.Nul_Free (To_String (Value)) and then not Contains_Line_Break (To_String (Value)));
   begin
      for Kind in Mapping_Kind loop
         declare
            Editor : Mapping_Editor renames Draft.Mappings (Kind);
         begin
            if (Length (Editor.Key) > 0 or else Length (Editor.Value) > 0)
              and then not Value_Is_Valid (Kind, Editor.Value)
            then
               return Mapping_Error_Key (Kind);
            end if;

            for Index in 1 .. Natural (Editor.Values.Length) loop
               if not Blank_Row (Editor.Keys, Editor.Values, Index)
                 and then not Value_Is_Valid (Kind, Editor.Values.Element (Index))
               then
                  return Mapping_Error_Key (Kind);
               end if;
            end loop;
         end;
      end loop;
      return "";
   end Draft_Mapping_Value_Error;
