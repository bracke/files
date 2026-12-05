with Files.Path_Checks;
separate (Files.Settings.Drafts)
   function Draft_Mapping_Value_Error
     (Draft : Settings_Draft)
      return String is
   begin
      if (Length (Draft.Filetype_Extension) > 0 or else Length (Draft.Filetype_Value) > 0)
        and then not Mapping_Value_Is_Valid (Trim (To_String (Draft.Filetype_Value)))
      then
         return "error.settings.invalid_mapping";
      end if;

      for Index in 1 .. Natural (Draft.Filetype_Values.Length) loop
         if not Blank_Row (Draft.Filetype_Keys, Draft.Filetype_Values, Index)
           and then not Mapping_Value_Is_Valid (Trim (To_String (Draft.Filetype_Values.Element (Index))))
         then
            return "error.settings.invalid_mapping";
         end if;
      end loop;

      if (Length (Draft.Icon_Filetype) > 0 or else Length (Draft.Icon_Value) > 0)
        and then not Mapping_Value_Is_Valid (Trim (To_String (Draft.Icon_Value)))
      then
         return "error.settings.invalid_mapping";
      end if;

      for Index in 1 .. Natural (Draft.Icon_Values.Length) loop
         if not Blank_Row (Draft.Icon_Keys, Draft.Icon_Values, Index)
           and then not Mapping_Value_Is_Valid (Trim (To_String (Draft.Icon_Values.Element (Index))))
         then
            return "error.settings.invalid_mapping";
         end if;
      end loop;

      if (Length (Draft.Open_Action_Token) > 0 or else Length (Draft.Open_Action_Command) > 0)
        and then
          (not Files.Path_Checks.Nul_Free (To_String (Draft.Open_Action_Command))
           or else Contains_Line_Break (To_String (Draft.Open_Action_Command)))
      then
         return "error.settings.invalid_open_action";
      end if;

      for Value of Draft.Open_Action_Commands loop
         if not Files.Path_Checks.Nul_Free (To_String (Value))
           or else Contains_Line_Break (To_String (Value))
         then
            return "error.settings.invalid_open_action";
         end if;
      end loop;

      return "";
   end Draft_Mapping_Value_Error;
