with Files.Preference_Types;
separate (Files.Settings.Path_References)
   procedure Set_Label
     (Settings : in out Settings_Model;
      Path     : String;
      Label    : Files.Preference_Types.Color_Label)
   is
      use type Files.Preference_Types.Color_Label;
      Existing : Natural := 0;
      Path_Key : Unbounded_String;
   begin
      Restamp (Settings.Paths);
      if not Persistent_Path_Is_Valid (Path) then
         return;
      end if;
      --  Every stored label that matches Path is Path's: two spellings of it
      --  may both be stored (a file written elsewhere, a merge). The first
      --  takes the label, the others go, so clearing it leaves none behind
      --  to show instead. Backwards, so a deletion moves nothing still to
      --  be looked at; compared in place, with no copy of a label.
      Path_Key := To_Unbounded_String (Key (Path));
      for Index in reverse Settings.Paths.Labels.First_Index .. Settings.Paths.Labels.Last_Index loop
         if Matches (To_String (Settings.Paths.Labels (Index).Path), Path, To_String (Path_Key)) then
            if Existing /= 0 then
               Settings.Paths.Labels.Delete (Existing);
            end if;
            Existing := Index;
         end if;
      end loop;
      if Label = Files.Preference_Types.No_Label then
         --  A note stays when the label goes.
         if Existing = 0 then
            null;
         elsif Length (Settings.Paths.Labels (Existing).Note) > 0 then
            Settings.Paths.Labels (Existing).Label := Label;
         else
            Settings.Paths.Labels.Delete (Existing);
         end if;
      elsif Existing /= 0 then
         Settings.Paths.Labels.Replace_Element
           (Existing, (Settings.Paths.Labels (Existing) with delta
                         Path => To_Unbounded_String (Path), Label => Label));
      else
         Settings.Paths.Labels.Append
           (Path_Label'(Path => To_Unbounded_String (Path), Label => Label, others => <>));
      end if;
   end Set_Label;
