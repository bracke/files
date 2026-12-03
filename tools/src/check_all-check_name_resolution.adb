separate (Check_All)
   procedure Check_Name_Resolution is
      LF : constant String := [1 => ASCII.LF];

      procedure Expect (Rule : String; Got, Wanted : String) is
      begin
         if Got /= Wanted then
            Report
              ("check_all's Name_Resolution no longer reads its sample of " & Rule & ": got """ & Got
               & """, wanted """ & Wanted & """");
         end if;
      end Expect;

      --  Every name For_Each_Resolved_Name (or _Call, Calls) visits in Source,
      --  one a line.
      function Visited (Source, Aliases, Units : String; Calls : Boolean := False) return String is
         Seen : Unbounded_String;

         procedure Note (Name : String; Next : Positive) is
            pragma Unreferenced (Next);
         begin
            Append (Seen, Name & ASCII.LF);
         end Note;
      begin
         if Calls then
            For_Each_Resolved_Call (Tokens.Tokens_Of (Source), Aliases, Units, Note'Access);
         else
            For_Each_Resolved_Name (Tokens.Tokens_Of (Source), Aliases, Units, Note'Access);
         end if;
         return To_String (Seen);
      end Visited;

      --  Every name the use clauses of Source list, "*" after one a "use
      --  all type" lists, one a line.
      function Used_Names (Source : String) return String is
         Seen : Unbounded_String;

         procedure Note (Name : String; First : Positive; All_Type : Boolean) is
            pragma Unreferenced (First);
         begin
            Append (Seen, Name & (if All_Type then "*" else "") & ASCII.LF);
         end Note;
      begin
         For_Each_Used_Name (Tokens.Tokens_Of (Source), Note'Access);
         return To_String (Seen);
      end Used_Names;

      --  The scopes a sample holds names in: Files holds Refresh.Start, and
      --  Files.Application.Windows its own Release_Window.
      function Holds (Scope, Name : String) return Boolean is
        ((Scope = "files" and then Name = "refresh.start")
         or else (Scope = "files.application.windows" and then Name = "release_window"));

      --  Got holds Line among its lines.
      procedure Expect_Line (Rule : String; Got, Line : String) is
      begin
         if not Has_Line (Got, Line) then
            Report
              ("check_all's Name_Resolution no longer reads its sample of " & Rule & ": """ & Line
               & """ not among """ & Got & """");
         end if;
      end Expect_Line;

      --  The samples that read sources from disk: a package renaming in one
      --  unit, a renaming of it in a child, and the use clauses a subunit
      --  sees in its parent's spec and body.
      procedure Check_Sources is
         --  Per process and swept by Cleanup_Temps, as every temporary of
         --  check_all's is: never in the worktree, where a run cut short
         --  would leave sources a later tree walk reads.
         Dir : constant String := Temp_Path ("name-resolution");

         procedure Write (Name, Text : String) is
            File : Ada.Text_IO.File_Type;
         begin
            Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Ada.Directories.Compose (Dir, Name));
            Ada.Text_IO.Put_Line (File, Text);
            Ada.Text_IO.Close (File);
         end Write;
      begin
         if Ada.Directories.Exists (Dir) then
            Ada.Directories.Delete_Tree (Dir);
         end if;
         Ada.Directories.Create_Directory (Dir);
         Write ("files.ads", "use Hostkit; package Files is package Fs renames Hostkit.Fs; end Files;");
         Write ("files.adb", "use Ada.Directories; package body Files is procedure A is separate; end Files;");
         Write ("files-a.adb", "separate (Files) procedure A is begin null; end A;");
         Write ("files-b.ads", "package Files.B is package G renames Fs; end Files.B;");
         declare
            Sources : constant Project_Tools.Files.Path_List :=
              [To_Unbounded_String (Ada.Directories.Compose (Dir, "files.ads")),
               To_Unbounded_String (Ada.Directories.Compose (Dir, "files-b.ads"))];
            Aliases : constant String := Package_Aliases ("hostkit.fs", Sources);
            Seen    : constant String :=
              Used_Units
                (Uses_Seen_By (Ada.Directories.Compose (Dir, "files-a.adb")), "", "hostkit" & LF & "ada.directories");
         begin
            Expect_Line ("a package renaming in another source", Aliases, "files:fs=hostkit.fs");
            Expect_Line ("a renaming of another unit's renaming", Aliases, "files.b:g=hostkit.fs");
            Expect_Line ("a use clause in a subunit's parent spec", Seen, "hostkit");
            Expect_Line ("a use clause in a subunit's parent body", Seen, "ada.directories");
         end;
         Ada.Directories.Delete_Tree (Dir);
      exception
         when others =>
            if Ada.Directories.Exists (Dir) then
               Ada.Directories.Delete_Tree (Dir);
            end if;
            raise;
      end Check_Sources;

      Chain : constant Tokens.Token_List := Tokens.Tokens_Of ("x := A.B.C;");
   begin
      Check_Sources;
      Expect_Line
        ("a name continuing from a used parent package",
         Visited ("use Hostkit; X := Fs.Create_Link (A, B);", "", "hostkit.fs"), "hostkit.fs.create_link");
      Expect
        ("a use all type, which makes no package's names direct",
         Used_Units (Tokens.Tokens_Of ("use all type Hostkit.Fs;"), "", "hostkit.fs"), "");
      Expect ("an alias spelled out", Spelled_Out ("ad.compose", "ad=ada.directories"), "ada.directories.compose");
      Expect ("a leading Standard dropped", Spelled_Out ("standard.ada.text_io.put", ""), "ada.text_io.put");
      Expect ("an alias in no scope a unit sees", Spelled_Out ("x.y", "xx=ada.directories"), "x.y");
      Expect
        ("the aliases a unit and its parents see",
         Aliases_Seen_By ("files:a=ada.directories" & LF & "files.b:c=gnat.os_lib" & LF & "files.bc:d=ada.text_io",
                          "files.b.e"),
         "a=ada.directories" & LF & "c=gnat.os_lib" & LF);
      Expect
        ("the names use clauses list",
         Used_Names ("use A.B, C; use type T; use all type U;"),
         "a.b" & LF & "c" & LF & "u*" & LF);
      Expect
        ("a use leading to a unit",
         Used_Units (Tokens.Tokens_Of ("use Ada.Streams; use Stream_IO;"), "", "ada.streams.stream_io"),
         "ada.streams.stream_io" & LF);
      Expect
        ("a use through an alias",
         Used_Units (Tokens.Tokens_Of ("use D;"), "d=ada.directories", "ada.directories"),
         "ada.directories" & LF);
      Expect ("a renaming a source writes", Local_Aliases (Tokens.Tokens_Of ("package D renames Ada.Directories;")),
              "d=ada.directories" & LF);
      Expect ("a dotted name's first word", Natural'Image (Name_Start (Chain, 7)), Natural'Image (3));
      Expect
        ("a name made direct by a use clause",
         Visited ("use Ada.Directories; X := Compose (A, B);", "", "ada.directories"),
         "x" & LF & "ada.directories.x" & LF & "compose" & LF & "ada.directories.compose" & LF
         & "a" & LF & "ada.directories.a" & LF
         & "b" & LF & "ada.directories.b" & LF);
      Expect
        ("a call through a renaming the source writes",
         Visited ("procedure Make (A, B : String) renames Hostkit.Fs.Create_Link; begin Make (P, Q);", "", "",
                  Calls => True),
         Visited ("procedure Make (A, B : String) renames Hostkit.Fs.Create_Link; begin Make (P, Q);", "", "")
         & "hostkit.fs.create_link" & LF);
      Expect ("a name an ancestor holds", Resolved_In_Scope ("refresh.start", "files.application.windows",
                                                             Holds'Access), "files.refresh.start");
      Expect ("a name the unit holds", Resolved_In_Scope ("release_window", "files.application.windows",
                                                          Holds'Access), "files.application.windows.release_window");
      Expect ("a name from the root", Resolved_In_Scope ("files.refresh.start", "files.application",
                                                         Holds'Access), "files.refresh.start");
   end Check_Name_Resolution;
