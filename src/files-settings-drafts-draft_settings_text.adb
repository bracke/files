separate (Files.Settings.Drafts)
   function Draft_Settings_Text
     (Draft : Settings_Draft)
      return String
   is
      Rows   : constant Settings_Draft := With_Pending_Rows (Draft);
      Result : Unbounded_String := Null_Unbounded_String;

      --  The settings file's section for each mapping.
      function Mapping_Section (Kind : Mapping_Kind) return String is
        (Section_Header
           (case Kind is
               when Filetype_Mapping    => Filetypes_Section,
               when Icon_Mapping        => Icons_Section,
               when Open_Action_Mapping => Open_Actions_Section));

      procedure Append_Line (Text : String := "") is
      begin
         Append (Result, Text);
         Append (Result, ASCII.LF);
      end Append_Line;
   begin
      --  The draft text is what Validate_Draft parses, so it carries the draft
      --  values verbatim (an invalid one must reach Parse to be reported). A
      --  required slot is always written, so an empty value is rejected; an
      --  optional slot only when it holds a value, so a bare draft round-trips
      --  to defaults. Settings the pane does not edit are left out.
      Append_Line (Section_Header (Settings_Section_Name));
      for Setting in Scalar_Setting loop
         case Pane_Slot_Of (Setting) is
            when Not_In_Pane =>
               null;
            when Pane_Required =>
               Append_Line (Scalar_Line (Setting, To_String (Draft.Scalars (Setting))));
            when Pane_Optional =>
               if Length (Draft.Scalars (Setting)) > 0 then
                  Append_Line (Scalar_Line (Setting, To_String (Draft.Scalars (Setting))));
               end if;
         end case;
      end loop;

      for Kind in Mapping_Kind loop
         declare
            Editor : Mapping_Editor renames Rows.Mappings (Kind);
         begin
            if not Editor.Keys.Is_Empty then
               Append_Line (Mapping_Section (Kind));
               for Index in 1 .. Natural (Editor.Keys.Length) loop
                  if not Blank_Row (Editor.Keys, Editor.Values, Index) then
                     declare
                        Value : constant String := To_String (Editor.Values.Element (Index));
                     begin
                        --  An open action's command is written as typed; a
                        --  filetype or icon name as a settings-file token.
                        Append_Line
                          (To_String (Editor.Keys.Element (Index)) & " = "
                           & (if Kind = Open_Action_Mapping then Value else Action_Token_Text (Value)));
                     end;
                  end if;
               end loop;
            end if;
         end;
      end loop;

      return To_String (Result);
   end Draft_Settings_Text;
