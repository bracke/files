separate (Files.Settings.Drafts)
   procedure Normalize_Draft
     (Draft : in out Settings_Draft)
   is
      --  Truncate Values to at most Count entries.
      --
      --  @param Values List to truncate in place.
      --  @param Count Maximum number of entries to keep.
      procedure Trim_To_Count
        (Values : in out Files.Types.String_Vectors.Vector;
         Count  : Natural) is
      begin
         while Natural (Values.Length) > Count loop
            Values.Delete (Natural (Values.Length));
         end loop;
      end Trim_To_Count;

      --  Pair one mapping's parallel lists and clamp its selection.
      --
      --  @param Editor The mapping editor to normalize.
      procedure Normalize_Pair (Editor : in out Mapping_Editor) is
         Count : constant Natural := Natural'Min (Natural (Editor.Keys.Length), Natural (Editor.Values.Length));
      begin
         Trim_To_Count (Editor.Keys, Count);
         Trim_To_Count (Editor.Values, Count);
         if Count = 0 then
            Editor.Index := 0;
            Editor.Key   := Null_Unbounded_String;
            Editor.Value := Null_Unbounded_String;
         else
            if Editor.Index = 0 or else Editor.Index > Count then
               Editor.Index := 1;
            end if;
            Editor.Key   := Editor.Keys.Element (Editor.Index);
            Editor.Value := Editor.Values.Element (Editor.Index);
         end if;
      end Normalize_Pair;
   begin
      for Editor of Draft.Mappings loop
         Normalize_Pair (Editor);
      end loop;
   end Normalize_Draft;
