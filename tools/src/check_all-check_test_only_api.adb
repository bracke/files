separate (Check_All)
   procedure Check_Test_Only_Api is
      --  The scan over the sources of one src/ tree: Flag is told each
      --  public subprogram no source but its own unit names, Checked how
      --  many public declarations it weighed.
      procedure Scan
        (Src     : String;
         Flag    : not null access procedure (Path, Name : String);
         Checked : out Natural) is separate;

      --  Below this many public declarations weighed, the scan of src/ found
      --  next to nothing and would pass for nothing.
      Floor : constant := 1_000;

      procedure Report_Public (Path, Name : String) is
      begin
         Report (Path & ": " & Name & " is public, but only its own unit and the suite name it;"
                 & " declare it in the private part and reach it through a *.Testing child");
      end Report_Public;

      --  A tree of samples, one for each rule CLAUDE.md states, scanned as
      --  src/ is: the declarations it must flag, and only those.
      procedure Check_Samples is
         --  Per process and swept by Cleanup_Temps, as every temporary of
         --  check_all's is.
         Dir     : constant String := Temp_Path ("test-only-api");
         --  "file:name" a line, the name as the scan reads it (lower case).
         Flagged : Unbounded_String;
         Count   : Natural;

         procedure Write (Name, Text : String) is
            File : Ada.Text_IO.File_Type;
         begin
            Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Ada.Directories.Compose (Dir, Name));
            Ada.Text_IO.Put_Line (File, Text);
            Ada.Text_IO.Close (File);
         end Write;

         procedure Note (Path, Name : String) is
         begin
            Append (Flagged, Ada.Directories.Simple_Name (Path) & ":" & Name & ASCII.LF);
         end Note;

         procedure Expect (Line : String; Is_Flagged : Boolean; Rule : String) is
         begin
            if Has_Line (To_String (Flagged), Line) /= Is_Flagged then
               Report ("check_all's Check_Test_Only_Api no longer tells " & Rule
                       & (if Is_Flagged then " (not flagged)" else " (flagged)"));
            end if;
         end Expect;

         --  How many times Line was flagged.
         function Times (Line : String) return Natural is
            Result : Natural := 0;

            procedure Count_Line (Text : String; Number : Positive) is
               pragma Unreferenced (Number);
            begin
               if Text = Line then
                  Result := Result + 1;
               end if;
            end Count_Line;
         begin
            For_Each_Line (To_String (Flagged), Count_Line'Access);
            return Result;
         end Times;
      begin
         if Ada.Directories.Exists (Dir) then
            Ada.Directories.Delete_Tree (Dir);
         end if;
         Ada.Directories.Create_Directory (Dir);
         Write ("files.ads", "package Files is end Files;");
         Write
           ("files-alpha.ads",
            "package Files.Alpha is" & ASCII.LF
            & "   procedure Lonely;" & ASCII.LF
            & "   procedure Called;" & ASCII.LF
            & "   procedure Used_Directly;" & ASCII.LF
            & "   procedure Over (A : Integer);" & ASCII.LF
            & "   procedure Over (A : Integer; B : Integer);" & ASCII.LF
            & "   procedure Private_Only;" & ASCII.LF
            & "   procedure Formal_Only (Value : Integer);" & ASCII.LF
            & "   procedure Renamed_Call;" & ASCII.LF
            & "   procedure Child_Bare;" & ASCII.LF
            & "   type T is tagged null record;" & ASCII.LF
            & "   procedure Op (X : T);" & ASCII.LF
            & "private" & ASCII.LF
            & "   procedure Inner renames Private_Only;" & ASCII.LF
            & "end Files.Alpha;");
         Write ("files-alpha-kid.ads", "package Files.Alpha.Kid is end Files.Alpha.Kid;");
         Write
           ("files-alpha-kid.adb",
            "package body Files.Alpha.Kid is" & ASCII.LF
            & "   procedure Go is begin Child_Bare; end Go;" & ASCII.LF
            & "end Files.Alpha.Kid;");
         Write ("files-beta.ads", "package Files.Beta is end Files.Beta;");
         Write
           ("files-beta.adb",
            "with Files.Alpha; use Files.Alpha;" & ASCII.LF
            & "package body Files.Beta is" & ASCII.LF
            & "   package R renames Files.Alpha;" & ASCII.LF
            & "   procedure Run is" & ASCII.LF
            & "   begin" & ASCII.LF
            & "      Files.Alpha.Called;" & ASCII.LF
            & "      Used_Directly;" & ASCII.LF
            & "      Over (1);" & ASCII.LF
            & "      Elsewhere (Formal_Only => 1);" & ASCII.LF
            & "      R.Renamed_Call;" & ASCII.LF
            & "      Op (V);" & ASCII.LF
            & "   end Run;" & ASCII.LF
            & "end Files.Beta;");
         Write
           ("files-gamma.ads",
            "with Files.Alpha;" & ASCII.LF
            & "package Files.Gamma is" & ASCII.LF
            & "   type U is new Files.Alpha.T with null record;" & ASCII.LF
            & "   overriding procedure Op (X : U);" & ASCII.LF
            & "end Files.Gamma;");
         Scan (Dir, Note'Access, Count);
         Expect ("files-alpha.ads:lonely", True, "a public subprogram no other source names");
         Expect ("files-alpha.ads:called", False, "a call written qualified");
         Expect ("files-alpha.ads:used_directly", False, "a call made direct by a use clause");
         Expect ("files-alpha.ads:renamed_call", False, "a call through a package renaming");
         Expect ("files-alpha.ads:child_bare", False, "a bare call in a child");
         Expect ("files-alpha.ads:op", False, "a call of a primitive");
         Expect ("files-gamma.ads:op", False, "an overriding operation, called by dispatch");
         Expect ("files-alpha.ads:private_only", True, "a use in the spec's own private part");
         Expect ("files-alpha.ads:formal_only", True, "a named-association formal of that name");
         if Times ("files-alpha.ads:over") /= 1 then
            Report ("check_all's Check_Test_Only_Api no longer tells an overload only the suite calls"
                    & " from its namesake production calls (flagged" & Natural'Image (Times ("files-alpha.ads:over"))
                    & " times, not once)");
         end if;
         --  Alpha's ten; Gamma's overriding Op is not weighed.
         if Count /= 10 then
            Report ("check_all's Check_Test_Only_Api weighed" & Natural'Image (Count)
                    & " of its samples' public declarations, not 10");
         end if;
         Ada.Directories.Delete_Tree (Dir);
      exception
         when others =>
            if Ada.Directories.Exists (Dir) then
               Ada.Directories.Delete_Tree (Dir);
            end if;
            raise;
      end Check_Samples;

      Checked : Natural;
   begin
      Check_Samples;
      Scan (Root & "/src", Report_Public'Access, Checked);
      if Checked < Floor then
         Report ("Check_Test_Only_Api weighed" & Natural'Image (Checked)
                 & " public declarations in src/, fewer than" & Natural'Image (Floor) & "; the scan is broken");
      end if;
   end Check_Test_Only_Api;
