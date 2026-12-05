with Files.Path_Checks;
with Ada.Directories;
with Files.IO.Capped_Files;
with Files.Diagnostics;
separate (Files.Settings.Storage)
   function Load_File
     (Path : String)
      return Settings_Parse_Result
   is
      use type Files.IO.Capped_Files.Read_Status;

      --  This file is loaded during startup and can contain paths and commands,
      --  but a legitimate configuration remains far below this size.  Read in
      --  bounded chunks so a corrupt file (including one enormous physical
      --  line) cannot make Text_IO allocate an attacker-selected amount first.
      Status : Files.IO.Capped_Files.Read_Status;
   begin
      if Path = "" or else not Files.Path_Checks.Nul_Free (Path) then
         return
           (Success   => False,
            Settings  => Default_Settings,
            Error_Key => To_Unbounded_String ("error.settings.load"));
      elsif Files.IO.Fs_Primitives.Entry_Is_Absent (Path) then
         --  Defaults only for a file surely not there: one that cannot be
         --  looked at fails the load, so it is not saved over with them.
         return
           (Success   => True,
            Settings  => Default_Settings,
            Error_Key => Null_Unbounded_String);
      elsif Files.IO.Fs_Primitives.Kind (Path) /= Ada.Directories.Ordinary_File then
         return
           (Success   => False,
            Settings  => Default_Settings,
            Error_Key => To_Unbounded_String ("error.settings.not_file"));
      end if;

      declare
         Text : constant String :=
           Files.IO.Capped_Files.Read_Capped
             (Path, Max_Settings_Text_Bytes, Files.IO.Capped_Files.Follow_Links, Status);
      begin
         if Status /= Files.IO.Capped_Files.Read_Complete then
            return
              (Success   => False,
               Settings  => Default_Settings,
               Error_Key => To_Unbounded_String ("error.settings.load"));
         end if;

         declare
            Parsed : constant Settings_Parse_Result := Parse (Text);
         begin
            if Parsed.Success then
               Note_Seen (Path, Text, Parsed.Settings);
            end if;
            return Parsed;
         end;
      end;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Settings");
         return
           (Success   => False,
            Settings  => Default_Settings,
            Error_Key => To_Unbounded_String ("error.settings.load"));
   end Load_File;
