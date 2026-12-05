separate (Files.Settings.Drafts)
   function Make_Draft
     (Settings : Settings_Model)
      return Settings_Draft
   is
      Result : Settings_Draft;

      --  Put Editor on its first row, when it has one.
      procedure Select_First (Editor : in out Mapping_Editor) is
      begin
         if not Editor.Keys.Is_Empty then
            Editor.Index := 1;
            Editor.Key   := Editor.Keys.Element (1);
            Editor.Value := Editor.Values.Element (1);
         end if;
      end Select_First;

      --  Fill Editor with Map's rows, sorted by key.
      procedure Fill (Editor : in out Mapping_Editor; Map : String_Maps.Map) is
         Keys : String_Vectors.Vector;
      begin
         for Cursor in Map.Iterate loop
            Keys.Append (To_Unbounded_String (String_Maps.Key (Cursor)));
         end loop;
         Sort (Keys);
         for Key of Keys loop
            Editor.Keys.Append (Key);
            Editor.Values.Append (To_Unbounded_String (Map.Element (To_String (Key))));
         end loop;
         Select_First (Editor);
      end Fill;
   begin
      for Setting in Scalar_Setting loop
         if Is_Pane_Setting (Setting) then
            Result.Scalars (Setting) := To_Unbounded_String (Scalar_Text (Settings, Setting));
         end if;
      end loop;

      Fill (Result.Mappings (Filetype_Mapping), Settings.Extension_Filetypes);
      Fill (Result.Mappings (Icon_Mapping), Settings.Icon_Mappings);

      declare
         Editor : Mapping_Editor renames Result.Mappings (Open_Action_Mapping);
         Keys   : String_Vectors.Vector;
      begin
         for Cursor in Settings.Open_Actions.Iterate loop
            Keys.Append (To_Unbounded_String (Action_Maps.Key (Cursor)));
         end loop;
         Sort (Keys);
         for Key of Keys loop
            Editor.Keys.Append (Key);
            Editor.Values.Append (To_Unbounded_String (Action_Text (Settings.Open_Actions.Element (To_String (Key)))));
         end loop;
         Select_First (Editor);
      end;

      Result.Shortcut_Overrides := Settings.Shortcut_Overrides;
      Result.Error_Key          := Null_Unbounded_String;
      Result.Valid              := True;
      return Result;
   end Make_Draft;
