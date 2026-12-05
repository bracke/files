with Files.IO.Capped_Files;
with Files.Diagnostics;
separate (Files.Settings.Storage)
   procedure Merge_From_File
     (Path     : String;
      Settings : in out Settings_Model;
      Merged   : out Boolean;
      Refused  : out Boolean)
   is
      use type Files.IO.Capped_Files.Read_Status;

      Status : Files.IO.Capped_Files.Read_Status;
   begin
      Merged := False;
      Refused := False;
      if not Seen_Known or else To_String (Seen_Path) /= Path or else Files.IO.Fs_Primitives.Entry_Is_Absent (Path) then
         return;
      end if;
      declare
         Text : constant String :=
           Files.IO.Capped_Files.Read_Capped (Path, Max_Settings_Text_Bytes, Files.IO.Capped_Files.Follow_Links,
                                              Status);
      begin
         if Status /= Files.IO.Capped_Files.Read_Complete or else Text = To_String (Seen_Text) then
            return;
         end if;
         declare
            Theirs : constant Settings_Parse_Result := Parse (Text);
            Base   : Settings_Model renames Seen_Base;
            Mine   : constant Settings_Model := Settings;
            Result : Settings_Model;
         begin
            if not Theirs.Success then
               Files.Diagnostics.Trace ("Files.Settings", "settings_changed_unloadable=" & Path);
               Refused := True;
               return;
            end if;
            Result := Merged_Settings (Base, Mine, Theirs.Settings);
            --  What the file says now is what this process has seen: were
            --  the save that follows to fail, the values adopted from it
            --  must not count as this process's own edits next time, or a
            --  later change the other process makes to them is reverted.
            --  Write restores the earlier record if it keeps Mine instead.
            Note_Seen (Path, Text, Theirs.Settings);
            Files.Diagnostics.Trace ("Files.Settings", "settings_merged_from_file=" & Path);
            Merged := not Same_Content (Result, Mine);
            Settings := Result;
         end;
      end;
   exception
      when Swallowed : others =>
         --  A file that cannot be compared is written as before.
         Files.Diagnostics.Note (Swallowed, "Files.Settings");
         Merged := False;
         Refused := False;
   end Merge_From_File;
