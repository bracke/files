separate (Check_All)
   procedure Check_Raw_File_System_Calls is
      --  No file is exempt: Files.IO.Fs_Primitives' wrappers call Hostkit too.
      LF : constant Character := ASCII.LF;

      --  Unit and subprogram, lower case, one a line.
      Banned : constant String :=
        "ada.directories.create_directory" & LF & "ada.directories.create_path" & LF
        & "ada.directories.delete_file" & LF & "ada.directories.delete_directory" & LF
        & "ada.directories.delete_tree" & LF & "ada.directories.start_search" & LF
        & "ada.directories.search" & LF
        & "ada.directories.full_name" & LF & "ada.directories.kind" & LF
        & "ada.directories.exists" & LF & "ada.directories.size" & LF
        & "ada.directories.modification_time" & LF & "ada.directories.current_directory" & LF
        & "ada.directories.rename" & LF & "ada.directories.copy_file" & LF
        & "gnat.os_lib.create_new_file" & LF & "gnat.os_lib.create_file" & LF
        & "gnat.os_lib.open_read" & LF & "gnat.os_lib.open_read_write" & LF
        & "gnat.os_lib.open_append" & LF & "gnat.os_lib.delete_file" & LF
        & "gnat.os_lib.normalize_pathname" & LF & "gnat.os_lib.is_directory" & LF
        & "gnat.os_lib.is_regular_file" & LF & "gnat.os_lib.rename_file" & LF
        & "gnat.os_lib.copy_file" & LF
        & "gnat.os_lib.is_owner_readable_file" & LF & "gnat.os_lib.is_owner_writable_file" & LF
        & "gnat.directory_operations.open" & LF & "gnat.directory_operations.read" & LF
        & "gnat.directory_operations.make_dir" & LF & "gnat.directory_operations.remove_dir" & LF
        & "ada.streams.stream_io.open" & LF & "ada.streams.stream_io.create" & LF
        & "ada.text_io.open" & LF & "ada.text_io.create" & LF
        & "ada.sequential_io.open" & LF & "ada.sequential_io.create" & LF
        & "ada.direct_io.open" & LF & "ada.direct_io.create" & LF
        & "ada.wide_text_io.open" & LF & "ada.wide_text_io.create" & LF
        & "ada.wide_wide_text_io.open" & LF & "ada.wide_wide_text_io.create" & LF
        & "ada.directories.set_directory" & LF
        & "gnat.os_lib.is_readable_file" & LF & "gnat.os_lib.is_writable_file" & LF
        & "gnat.os_lib.set_writable" & LF & "gnat.os_lib.set_read_only" & LF
        & "gnat.os_lib.set_executable" & LF & "gnat.os_lib.file_time_stamp" & LF
        & "gnat.os_lib.is_symbolic_link" & LF & "gnat.directory_operations.change_dir" & LF
        --  Is_Executable_File answers wrong on Windows rather than failing.
        & "gnat.os_lib.is_executable_file" & LF
        & "gnat.os_lib.set_file_last_modify_time_stamp" & LF & "gnat.os_lib.copy_time_stamps" & LF
        & "gnat.os_lib.set_non_writable" & LF & "gnat.os_lib.set_readable" & LF
        & "gnat.os_lib.set_non_readable" & LF & "gnat.os_lib.set_non_executable" & LF
        & "gnat.directory_operations.get_current_dir";

      --  C library and Win32 file calls a source may not import itself
      --  (pragma Import, or an Import aspect's External_Name or Link_Name):
      --  they go through Hostkit, which knows each host's path rules.
      Banned_Imports : constant String :=
        "open" & LF & "open64" & LF & "openat" & LF & "creat" & LF & "fopen" & LF & "fopen64" & LF
        & "stat" & LF & "stat64" & LF & "lstat" & LF & "lstat64" & LF & "fstatat" & LF & "access" & LF
        & "unlink" & LF & "unlinkat" & LF & "rename" & LF & "renameat" & LF & "mkdir" & LF & "rmdir" & LF
        & "opendir" & LF & "readdir" & LF & "chmod" & LF & "chown" & LF & "lchown" & LF & "utime" & LF
        & "utimes" & LF & "utimensat" & LF & "realpath" & LF & "symlink" & LF & "readlink" & LF & "link" & LF
        & "truncate" & LF & "_wopen" & LF & "_wfopen" & LF & "_wstat" & LF & "_wstat64" & LF
        & "createfilew" & LF & "createfilea" & LF & "deletefilew" & LF & "movefileexw" & LF
        & "findfirstfilew" & LF & "getfileattributesw" & LF & "getfileattributesexw" & LF
        & "createdirectoryw" & LF & "removedirectoryw";

      --  Every package renaming or instantiation of one of the units in
      --  src/, read where it is seen: a subunit calls through its parent's.
      All_Aliases : constant String := Package_Aliases (File_System_Units);

      procedure Check_File (Path : String) is
         Toks    : constant Tokens.Token_List := Tokens.Tokens_Of (Project_Tools.Files.Read_Raw_File (Path));
         --  The use clauses its spec, ancestors and parent bodies make
         --  direct here ("use Ada;" in a parent body), then the source.
         Seen    : constant Tokens.Token_List := Tokens.Token_Vectors."&" (Uses_Seen_By (Path), Toks);
         Aliases : constant String := Aliases_Seen_By (All_Aliases, Unit_Of_File (Path));
         Refused : Unbounded_String;

         procedure Refuse (Name : String; Why : String) is
         begin
            if not Has_Line (To_String (Refused), Name) then
               Append (Refused, Name & LF);
               Report (Path & ": " & Why & " " & Name & ", which GNAT refuses past 260 characters on Windows;"
                  & " use Files.IO.Fs_Primitives or Hostkit");
            end if;
         end Refuse;

         procedure Check_Name (Name : String; Next : Positive) is
            pragma Unreferenced (Next);
         begin
            if Has_Line (Banned, Name) then
               Refuse (Name, "calls");
            end if;
         end Check_Name;

         procedure Check_Use (Unit : String; Number : Positive) is
            pragma Unreferenced (Number);
         begin
            Refuse (Unit, "uses");
         end Check_Use;

         --  Whether the literal at Index names a banned C or Win32 file call
         --  imported here.
         procedure Check_Import (Index : Positive) is
            Name : constant String := To_String (Toks (Index).Text);
         begin
            if Has_Line (Banned_Imports, Name) then
               Report (Path & ": imports the file call " & Name & " itself; call it through Hostkit, which "
                  & "knows each host's path rules");
            end if;
         end Check_Import;

         Pragma_Depth : Natural := 0;
         In_Import    : Boolean := False;
      begin
         for Index in Toks.First_Index .. Toks.Last_Index loop
            if Tokens."=" (Toks (Index).Kind, Tokens.Literal) and then not Toks (Index).Is_Character then
               if Index >= Toks.First_Index + 2
                 and then Tokens.Is_Symbol (Toks (Index - 1), "=>")
                 and then (Tokens.Is_Word (Toks (Index - 2), "external_name")
                           or else Tokens.Is_Word (Toks (Index - 2), "link_name"))
               then
                  Check_Import (Index);
               elsif In_Import then
                  Check_Import (Index);
               end if;
            elsif Index + 2 <= Toks.Last_Index
              and then Tokens.Is_Word (Toks (Index), "pragma")
              and then (Tokens.Is_Word (Toks (Index + 1), "import")
                        or else Tokens.Is_Word (Toks (Index + 1), "interface"))
            then
               In_Import := True;
               Pragma_Depth := 0;
            elsif In_Import and then Tokens.Is_Symbol (Toks (Index), "(") then
               Pragma_Depth := Pragma_Depth + 1;
            elsif In_Import and then Tokens.Is_Symbol (Toks (Index), ")") then
               Pragma_Depth := Pragma_Depth - 1;
               In_Import := Pragma_Depth > 0;
            end if;
         end loop;
         For_Each_Resolved_Name (Seen, Aliases, File_System_Units, Check_Name'Access);
         --  Each use clause is refused where it is written.
         For_Each_Line (Used_Units (Toks, Aliases, File_System_Units), Check_Use'Access);
      end Check_File;
   begin
      for Item of Project_Tools.Files.List_Tree (Root & "/src", "*.ad?", Generated_Directories) loop
         Check_File (To_String (Item));
      end loop;
   end Check_Raw_File_System_Calls;
