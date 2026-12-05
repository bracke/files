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
        & "gnat.directory_operations.get_current_dir" & LF
        --  Access and temporary-file calls: the access ones answer by the
        --  C library's rules (wrong on Windows), the others create by path.
        & "gnat.os_lib.is_read_accessible_file" & LF & "gnat.os_lib.is_write_accessible_file" & LF
        & "gnat.os_lib.create_temp_file" & LF & "gnat.os_lib.create_temp_output_file" & LF
        & "gnat.os_lib.create_output_text_file" & LF
        & "system.os_lib.is_read_accessible_file" & LF & "system.os_lib.is_write_accessible_file" & LF
        & "system.os_lib.create_temp_file" & LF & "system.os_lib.create_temp_output_file" & LF
        & "system.os_lib.create_output_text_file" & LF
        & "system.os_lib.is_owner_readable_file" & LF & "system.os_lib.is_owner_writable_file" & LF
        --  System.OS_Lib is what GNAT.OS_Lib renames: its path calls alike.
        & "system.os_lib.create_new_file" & LF & "system.os_lib.create_file" & LF
        & "system.os_lib.open_read" & LF & "system.os_lib.open_read_write" & LF
        & "system.os_lib.open_append" & LF & "system.os_lib.delete_file" & LF
        & "system.os_lib.normalize_pathname" & LF & "system.os_lib.is_directory" & LF
        & "system.os_lib.is_regular_file" & LF & "system.os_lib.rename_file" & LF
        & "system.os_lib.copy_file" & LF & "system.os_lib.is_symbolic_link" & LF
        & "system.os_lib.is_readable_file" & LF & "system.os_lib.is_writable_file" & LF
        & "system.os_lib.is_executable_file" & LF & "system.os_lib.file_time_stamp" & LF
        & "system.os_lib.set_writable" & LF & "system.os_lib.set_read_only" & LF
        & "system.os_lib.set_executable" & LF & "system.os_lib.set_readable" & LF
        & "system.os_lib.set_non_writable" & LF & "system.os_lib.set_non_readable" & LF
        & "system.os_lib.set_non_executable" & LF & "system.os_lib.set_file_last_modify_time_stamp" & LF
        & "system.os_lib.copy_time_stamps" & LF
        --  The C library binding the runtime uses.
        & "system.crtl.fopen" & LF & "system.crtl.freopen" & LF & "system.crtl.open_read" & LF
        & "system.crtl.open_write" & LF & "system.crtl.open_create" & LF & "system.crtl.unlink" & LF
        & "system.crtl.rename" & LF & "system.crtl.mkdir" & LF & "system.crtl.chdir" & LF
        & "system.crtl.rmdir" & LF & "system.crtl.stat" & LF & "system.crtl.opendir" & LF
        & "gnat.directory_operations.iteration.find" & LF
        & "gnat.directory_operations.iteration.wildcard_iterator" & LF
        & "gnat.directory_operations.iteration.regexp_iterator";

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
        & "createdirectoryw" & LF & "removedirectoryw"
        & LF & "ftruncate" & LF & "ftruncate64" & LF & "truncate64" & LF & "fchmod" & LF & "fchmodat" & LF
        & "fchown" & LF & "fchownat" & LF & "linkat" & LF & "symlinkat" & LF & "mkdirat" & LF & "readlinkat" & LF
        & "renameat2" & LF & "statx" & LF & "fstat" & LF & "fstat64" & LF & "faccessat" & LF & "futimens" & LF
        & "stat$inode64" & LF & "lstat$inode64" & LF & "fstat$inode64" & LF & "readdir$inode64" & LF
        & "createhardlinkw" & LF & "createsymboliclinkw" & LF & "setfileattributesw" & LF & "setfiletime" & LF
        & "copyfilew" & LF & "copyfileexw" & LF & "replacefilew" & LF & "movefilew" & LF & "movefilewithprogressw"
        & LF & "_wunlink" & LF & "_wrename" & LF & "_wmkdir" & LF & "_wrmdir" & LF & "_wchmod" & LF & "_waccess"
        & LF & "_wremove" & LF & "remove" & LF & "fdopendir" & LF & "scandir" & LF & "nftw" & LF & "ftw"
        & LF & "chdir" & LF & "_wchdir" & LF & "getcwd" & LF & "_wgetcwd" & LF & "statvfs" & LF & "statvfs64"
        & LF & "statfs" & LF & "mkstemp" & LF & "mkstemps" & LF & "mkdtemp" & LF & "freopen" & LF & "freopen64"
        & LF & "_wfreopen" & LF & "findfirstfileexw" & LF & "findfirstfilea" & LF & "findnextfilew"
        & LF & "getdiskfreespaceexw" & LF & "setcurrentdirectoryw" & LF & "getcurrentdirectoryw"
        --  GLib and gdk-pixbuf calls that open a path by the C library's
        --  rules (a file is read through Files.IO and fed to a loader).
        & LF & "g_fopen" & LF & "g_open" & LF & "g_stat" & LF & "g_lstat" & LF & "g_unlink" & LF & "g_rename"
        & LF & "g_mkdir" & LF & "g_remove" & LF & "g_rmdir" & LF & "g_file_get_contents" & LF
        & "g_file_set_contents" & LF & "gdk_pixbuf_get_file_info" & LF & "gdk_pixbuf_new_from_file" & LF
        & "gdk_pixbuf_new_from_file_at_size" & LF & "gdk_pixbuf_new_from_file_at_scale" & LF & "gdk_pixbuf_save"
        & LF & "gdk_pixbuf_savev"
        --  Flushes: a write is made durable through Files.IO.Durability
        --  alone, the one place a test can make a flush fail (see
        --  Check_Durability_Calls).
        & LF & "fsync" & LF & "fdatasync" & LF & "fcntl" & LF & "sync_file_range" & LF & "syncfs"
        & LF & "flushfilebuffers";

      --  Report through Refused each banned C or Win32 file call Toks
      --  imports: named by an External_Name or Link_Name (a pragma's
      --  positional literal or an aspect's), or, with neither, by the Ada
      --  name itself, which is then the name linked to -- "pragma Import
      --  (C, Unlink);" and "procedure Unlink ... with Import, Convention =>
      --  C;" both link "unlink".
      procedure Check_Imports
        (Toks    : Tokens.Token_List;
         Refused : not null access procedure (Name : String))
      is
         use Tokens;

         procedure Check (Name : String) is
         begin
            if Has_Line (Banned_Imports, Name) then
               Refused (Name);
            end if;
         end Check;

         --  The text a string constant the source declares holds
         --  ("Name : constant String := ""stat"";"), or "" for none: an
         --  External_Name given through one names what the literal does.
         function Constant_Text (Name : String) return String is
         begin
            for Index in Toks.First_Index .. Toks.Last_Index loop
               if Word_At (Toks, Index, Name) and then Symbol_At (Toks, Index + 1, ":")
                 and then Word_At (Toks, Index + 2, "constant")
               then
                  for Here in Index + 3 .. Toks.Last_Index loop
                     exit when Symbol_At (Toks, Here, ";");
                     if Toks (Here).Kind = Literal and then not Toks (Here).Is_Character then
                        return To_String (Toks (Here).Text);
                     end if;
                  end loop;
               end if;
            end loop;
            return "";
         end Constant_Text;

         --  Check the name given at Toks (At_Index): a literal, or a constant
         --  holding one.
         procedure Check_Given (At_Index : Natural) is
         begin
            if At_Index in Toks.First_Index .. Toks.Last_Index then
               if Toks (At_Index).Kind = Literal then
                  Check (To_String (Toks (At_Index).Text));
               elsif Toks (At_Index).Kind = Word then
                  Check (Constant_Text (To_String (Toks (At_Index).Text)));
               end if;
            end if;
         end Check_Given;

         Index : Natural := Toks.First_Index;
      begin
         while Index <= Toks.Last_Index loop
            if Word_At (Toks, Index, "pragma")
              and then (Word_At (Toks, Index + 1, "import") or else Word_At (Toks, Index + 1, "interface"))
              and then Symbol_At (Toks, Index + 2, "(")
            then
               --  Its arguments, to the closing parenthesis: the entity is
               --  the second (or the one named Entity); a literal names
               --  what it links.
               declare
                  Depth    : Natural := 0;
                  Argument : Positive := 1;
                  Entity   : Unbounded_String;
                  Named    : Boolean := False;
                  Here     : Positive := Index + 2;
               begin
                  while Here <= Toks.Last_Index loop
                     if Symbol_At (Toks, Here, "(") then
                        Depth := Depth + 1;
                     elsif Symbol_At (Toks, Here, ")") then
                        Depth := Depth - 1;
                        exit when Depth = 0;
                     elsif Depth = 1 and then Symbol_At (Toks, Here, ",") then
                        Argument := Argument + 1;
                     elsif Toks (Here).Kind = Literal and then not Toks (Here).Is_Character then
                        Named := True;
                        Check (To_String (Toks (Here).Text));
                     elsif Depth = 1 and then Toks (Here).Kind = Word then
                        if Word_At (Toks, Here, "external_name") or else Word_At (Toks, Here, "link_name") then
                           Named := True;
                           Check_Given (Here + 2);
                           Here := Here + 2;
                        elsif Argument >= 3 and then not Symbol_At (Toks, Here + 1, "=>")
                          and then not Symbol_At (Toks, Here - 1, "=>")
                        then
                           --  A positional External_Name given by a constant.
                           Named := True;
                           Check_Given (Here);
                        elsif Word_At (Toks, Here, "entity") and then Symbol_At (Toks, Here + 1, "=>") then
                           Argument := 2;
                        elsif Argument = 2 and then Entity = Null_Unbounded_String
                          and then not Symbol_At (Toks, Here + 1, "=>")
                        then
                           Entity := Toks (Here).Text;
                        end if;
                     end if;
                     Here := Here + 1;
                  end loop;
                  if not Named and then Entity /= Null_Unbounded_String then
                     Check (To_String (Entity));
                  end if;
                  Index := Here;
               end;
            elsif (Word_At (Toks, Index, "procedure") or else Word_At (Toks, Index, "function"))
              and then Index < Toks.Last_Index and then Toks (Index + 1).Kind = Word
              --  "access function return T": an anonymous profile, no
              --  declaration.
              and then not Word_At (Toks, Index + 1, "return")
            then
               --  A subprogram declaration: an Import aspect before its ';'
               --  (outside its parameter list) links its own name, or the
               --  External_Name or Link_Name given.
               declare
                  Name     : constant String := To_String (Toks (Index + 1).Text);
                  Depth    : Natural := 0;
                  Imported : Boolean := False;
                  Named    : Boolean := False;
                  Aspects  : Boolean := False;
                  Here     : Positive := Index + 2;
               begin
                  while Here <= Toks.Last_Index loop
                     if Symbol_At (Toks, Here, "(") then
                        Depth := Depth + 1;
                     elsif Symbol_At (Toks, Here, ")") then
                        --  A parenthesis this declaration did not open ends
                        --  it: it was a profile inside another's list.
                        exit when Depth = 0;
                        Depth := Depth - 1;
                     elsif Depth = 0 and then (Symbol_At (Toks, Here, ";") or else Word_At (Toks, Here, "is")
                                               or else Word_At (Toks, Here, "renames"))
                     then
                        exit;
                     elsif Depth = 0 and then Word_At (Toks, Here, "with") then
                        Aspects := True;
                     elsif Aspects and then Depth = 0 and then Word_At (Toks, Here, "import")
                       and then not (Symbol_At (Toks, Here + 1, "=>") and then Word_At (Toks, Here + 2, "false"))
                     then
                        Imported := True;
                     elsif Aspects and then Depth = 0
                       and then (Word_At (Toks, Here, "external_name") or else Word_At (Toks, Here, "link_name"))
                     then
                        Named := True;
                        Check_Given (Here + 2);
                     end if;
                     Here := Here + 1;
                  end loop;
                  if Imported and then not Named then
                     Check (Name);
                  end if;
                  Index := Index + 1;
               end;
            else
               Index := Index + 1;
            end if;
         end loop;
      end Check_Imports;

      --  What Check_Imports must tell apart, checked before any source: a
      --  tokenizer change must not silently turn it off.
      Import_Samples : constant Guard_Sample_List :=
        [Sample ("function Stat (P : chars_ptr; B : System.Address) return int;" & LF
                 & "pragma Import (C, Stat, ""stat"");", Flagged => True),
         Sample ("procedure Unlink (P : chars_ptr);" & LF & "pragma Import (C, Unlink);", Flagged => True),
         Sample ("pragma Import (Convention => C, Entity => Rmdir);", Flagged => True),
         Sample ("function Rename (A, B : chars_ptr) return int with Import, Convention => C;", Flagged => True),
         Sample ("function Move (A, B : System.Address) return Bool" & LF
                 & "  with Import, Convention => Stdcall, External_Name => ""MoveFileW"";", Flagged => True),
         Sample ("function Sync (D : int) return int;" & LF & "pragma Import (C, Sync, ""fsync"");",
                 Flagged => True),
         Sample ("function Flush (H : System.Address) return Bool" & LF
                 & "  with Import, Convention => Stdcall, External_Name => ""FlushFileBuffers"";", Flagged => True),
         Sample ("function Getpid return int with Import, Convention => C, External_Name => ""getpid"";",
                 Flagged => False),
         Sample ("function Getpid return int;" & LF & "pragma Import (C, Getpid);", Flagged => False),
         Sample ("function Find (Search : not null access function return Natural) return Natural;",
                 Flagged => False),
         Sample ("function Rename (A, B : String) return Boolean is (A = B);", Flagged => False),
         Sample ("function Open (P : String) return Boolean with Import => False;", Flagged => False),
         Sample ("Stat_Name : constant String := ""stat"";" & LF
                 & "function Stat (P : chars_ptr) return int with Import, Convention => C, External_Name => Stat_Name;",
                 Flagged => True),
         Sample ("Name : constant String := ""unlink"";" & LF & "procedure Rm (P : chars_ptr);" & LF
                 & "pragma Import (C, Rm, Name);", Flagged => True),
         Sample ("Pid_Name : constant String := ""getpid"";" & LF
                 & "function Pid return int with Import, Convention => C, External_Name => Pid_Name;",
                 Flagged => False),
         Sample ("function Info (F : chars_ptr; W, H : access int) return System.Address" & LF
                 & "  with Import, Convention => C, External_Name => ""gdk_pixbuf_get_file_info"";", Flagged => True)];

      --  Every package renaming or instantiation of one of the units in
      --  src/, read where it is seen: a subunit calls through its parent's.
      All_Aliases : constant String := Package_Aliases (File_System_Units, Ada_Sources);

      --  Calls the list above must keep refusing, and one it must not.
      Call_Samples : constant Guard_Sample_List :=
        [Sample ("if GNAT.OS_Lib.Is_Write_Accessible_File (Path) then null; end if;", Flagged => True),
         Sample ("Ok := System.OS_Lib.Is_Owner_Readable_File (Path);", Flagged => True),
         Sample ("GNAT.OS_Lib.Create_Temp_File (Fd, Name);", Flagged => True),
         Sample ("Ok := Files.IO.Fs_Primitives.Entry_Exists (Path);", Flagged => False)];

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

         procedure Import_Refused (Name : String) is
         begin
            Report (Path & ": imports the file call " & Name & " itself; call it through Hostkit, which "
               & "knows each host's path rules");
         end Import_Refused;
      begin
         Check_Imports (Toks, Import_Refused'Access);
         --  Interfaces.C_Streams opens and removes files by path with the C
         --  library's own rules: as an import would.
         for Index in Toks.First_Index .. Toks.Last_Index loop
            if Word_At (Toks, Index, "interfaces") and then Symbol_At (Toks, Index + 1, ".")
              and then Word_At (Toks, Index + 2, "c_streams")
            then
               Report (Path & ": uses Interfaces.C_Streams, whose calls reach files by path with the C library's"
                  & " own rules; use Files.IO.Fs_Primitives or Hostkit");
               exit;
            end if;
         end loop;
         For_Each_Resolved_Name (Seen, Aliases, File_System_Units, Check_Name'Access);
         --  Each use clause is refused where it is written.
         For_Each_Line (Used_Units (Toks, Aliases, File_System_Units), Check_Use'Access);
      end Check_File;

      --  Whether Check_Imports refuses an import in Text.
      function Imports_Banned (Text : String) return Boolean is
         Found : Boolean := False;

         procedure Note (Name : String) is
            pragma Unreferenced (Name);
         begin
            Found := True;
         end Note;
      begin
         Check_Imports (Tokens.Tokens_Of (Text), Note'Access);
         return Found;
      end Imports_Banned;

      --  Whether Text calls a banned subprogram.
      function Calls_Banned (Text : String) return Boolean is
         Found : Boolean := False;

         procedure Note (Name : String; Next : Positive) is
            pragma Unreferenced (Next);
         begin
            Found := Found or else Has_Line (Banned, Name);
         end Note;
      begin
         For_Each_Resolved_Name (Tokens.Tokens_Of (Text), "", File_System_Units, Note'Access);
         return Found;
      end Calls_Banned;
   begin
      Require_Tells_Apart
        ("Check_Raw_File_System_Calls", "import sample", Import_Samples, Imports_Banned'Access,
         Flagged_Is => "a banned one", Quiet_Is => "an allowed import");
      Require_Tells_Apart
        ("Check_Raw_File_System_Calls", "call sample", Call_Samples, Calls_Banned'Access,
         Flagged_Is => "a banned one", Quiet_Is => "an allowed call");
      for Item of Project_Tools.Files.List_Tree (Root & "/src", "*.ad?", Generated_Directories) loop
         Check_File (To_String (Item));
      end loop;
   end Check_Raw_File_System_Calls;
