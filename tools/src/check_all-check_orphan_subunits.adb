separate (Check_All)
   procedure Check_Orphan_Subunits is
      use Tokens;
      LF : constant Character := ASCII.LF;

      --  The parent ("files.rendering") and the name ("build_frame") Text
      --  declares itself a subunit of, lower case, joined by "|"; "" when
      --  Text is no subunit. A subunit's "separate (P)" opens its unit,
      --  after its context clauses: the word follows ";" or the start, and a
      --  "(" follows it -- a stub's "is separate;" is neither.
      function Separate_Of (Text : String) return String is
         Toks : constant Token_List := Tokens_Of (Text);
      begin
         for Index in Toks.First_Index .. Toks.Last_Index loop
            if Is_Word (Toks (Index), "separate") and then Symbol_At (Toks, Index + 1, "(")
              and then (Index = Toks.First_Index or else Symbol_At (Toks, Index - 1, ";"))
            then
               declare
                  Parent : Unbounded_String;
                  Spot   : Positive := Index + 2;
               begin
                  while Spot <= Toks.Last_Index and then not Is_Symbol (Toks (Spot), ")") loop
                     Append (Parent, To_String (Toks (Spot).Text));
                     Spot := Spot + 1;
                  end loop;
                  Spot := Spot + 1;
                  while Spot <= Toks.Last_Index
                    and then (Is_Word (Toks (Spot), "overriding") or else Is_Word (Toks (Spot), "not")
                              or else Is_Word (Toks (Spot), "procedure") or else Is_Word (Toks (Spot), "function")
                              or else Is_Word (Toks (Spot), "package") or else Is_Word (Toks (Spot), "task")
                              or else Is_Word (Toks (Spot), "protected") or else Is_Word (Toks (Spot), "body"))
                  loop
                     Spot := Spot + 1;
                  end loop;
                  if Spot > Toks.Last_Index or else Toks (Spot).Kind /= Word then
                     return "";
                  end if;
                  return To_String (Parent) & "|" & To_String (Toks (Spot).Text);
               end;
            end if;
         end loop;
         return "";
      end Separate_Of;

      --  The names Text declares body stubs for ("X ... is separate;"),
      --  lower case, one a line. A stub's name is the word after the
      --  nearest "procedure", "function" or "body" before its "is" outside
      --  parentheses, so an access-to-subprogram parameter's "procedure" is
      --  passed over.
      function Stubs_Of (Text : String) return String is
         Toks   : constant Token_List := Tokens_Of (Text);
         Result : Unbounded_String;
      begin
         for Index in Toks.First_Index + 1 .. Toks.Last_Index loop
            if Is_Word (Toks (Index), "separate") and then Is_Word (Toks (Index - 1), "is") then
               declare
                  Depth : Natural := 0;
                  Spot  : Natural := Index - 2;
               begin
                  while Spot >= Toks.First_Index loop
                     if Is_Symbol (Toks (Spot), ")") then
                        Depth := Depth + 1;
                     elsif Is_Symbol (Toks (Spot), "(") then
                        exit when Depth = 0;
                        Depth := Depth - 1;
                     elsif Depth = 0
                       and then (Is_Word (Toks (Spot), "procedure") or else Is_Word (Toks (Spot), "function")
                                 or else Is_Word (Toks (Spot), "body"))
                     then
                        if Spot < Toks.Last_Index and then Toks (Spot + 1).Kind = Word then
                           Append (Result, To_String (Toks (Spot + 1).Text) & LF);
                        end if;
                        exit;
                     elsif Depth = 0 and then Is_Symbol (Toks (Spot), ";") then
                        exit;
                     end if;
                     Spot := Spot - 1;
                  end loop;
               end;
            end if;
         end loop;
         return To_String (Result);
      end Stubs_Of;

      --  A sample is the parent body, a line "%%", then the subunit: True
      --  when the subunit has no stub in that body.
      function Orphaned (Sample_Text : String) return Boolean is
         Split : constant Natural := Ada.Strings.Fixed.Index (Sample_Text, LF & "%%" & LF);
         Sub   : constant String := Separate_Of (Sample_Text (Split + 4 .. Sample_Text'Last));
         Bar   : constant Natural := Ada.Strings.Fixed.Index (Sub, "|");
      begin
         return Sub /= ""
           and then not Has_Line (Stubs_Of (Sample_Text (Sample_Text'First .. Split - 1)), Sub (Bar + 1 .. Sub'Last));
      end Orphaned;

      Samples : constant Guard_Sample_List :=
        [Sample ("package body P is" & LF & "   procedure A is separate;" & LF & "end P;" & LF & "%%" & LF
                 & "separate (P)" & LF & "procedure A is begin null; end A;",
                 Flagged => False),
         --  The stub is gone, the subunit's file stays: never compiled.
         Sample ("package body P is" & LF & "   procedure B is begin null; end B;" & LF & "end P;" & LF & "%%"
                 & LF & "separate (P)" & LF & "procedure A is begin null; end A;",
                 Flagged => True),
         --  An access-to-subprogram parameter's "procedure" is not the
         --  stub's name.
         Sample ("package body P is" & LF
                 & "   procedure Scan (Flag : not null access procedure (X : Integer)) is separate;" & LF
                 & "end P;" & LF & "%%" & LF
                 & "with Ada.Text_IO;" & LF & "separate (P)" & LF
                 & "procedure Scan (Flag : not null access procedure (X : Integer)) is begin null; end Scan;",
                 Flagged => False),
         Sample ("package body P is" & LF & "   package body Inner is separate;" & LF
                 & "   function F return Integer is separate;" & LF & "end P;" & LF & "%%" & LF
                 & "separate (P)" & LF & "package body Inner is end Inner;",
                 Flagged => False),
         --  Another subunit's stub is no stub for this one.
         Sample ("package body P is" & LF & "   procedure C is separate;" & LF & "end P;" & LF & "%%" & LF
                 & "separate (P) function F return Integer is begin return 0; end F;",
                 Flagged => True),
         --  A stub in the parent is not itself a subunit.
         Sample ("package body P is" & LF & "   procedure C is separate;" & LF & "end P;" & LF & "%%" & LF
                 & "package body Q is" & LF & "   procedure D is separate;" & LF & "end Q;",
                 Flagged => False)];

      --  Every subunit under Tree: its file is named after its parent and
      --  itself, and its parent's body in Tree declares its stub; fewer
      --  than Floor subunits means the scan no longer finds them.
      procedure Check_Tree (Tree : String; Floor : Natural) is
         Sources : constant Project_Tools.Files.Path_List :=
           Project_Tools.Files.List_Tree (Tree, "*.adb", Generated_Directories);
         Found   : Natural := 0;

         --  The path in Sources whose simple name is Name, "" when none.
         function Path_Named (Name : String) return String is
         begin
            for Item of Sources loop
               if Ada.Characters.Handling.To_Lower (Ada.Directories.Simple_Name (To_String (Item))) = Name then
                  return To_String (Item);
               end if;
            end loop;
            return "";
         end Path_Named;

         function File_Stem (Unit : String) return String is
            Result : String := Unit;
         begin
            for C of Result loop
               if C = '.' then
                  C := '-';
               end if;
            end loop;
            return Result;
         end File_Stem;
      begin
         for Item of Sources loop
            declare
               Path : constant String := To_String (Item);
               Sub  : constant String := Separate_Of (Project_Tools.Files.Read_Raw_File (Path));
            begin
               if Sub /= "" then
                  Found := Found + 1;
                  declare
                     Bar      : constant Natural := Ada.Strings.Fixed.Index (Sub, "|");
                     Parent   : constant String := Sub (Sub'First .. Bar - 1);
                     Name     : constant String := Sub (Bar + 1 .. Sub'Last);
                     Expected : constant String := File_Stem (Parent) & "-" & Name & ".adb";
                     Body_At  : constant String := Path_Named (File_Stem (Parent) & ".adb");
                  begin
                     if Ada.Characters.Handling.To_Lower (Ada.Directories.Simple_Name (Path)) /= Expected then
                        Report (Path & ": subunit " & Parent & "." & Name & " belongs in " & Expected
                                & "; under another name it is never compiled");
                     elsif Body_At = "" then
                        Report (Path & ": subunit of " & Parent & ", whose body is not found");
                     elsif not Has_Line (Stubs_Of (Project_Tools.Files.Read_Raw_File (Body_At)), Name) then
                        Report (Path & ": " & Body_At & " declares no stub for " & Name
                                & " (is separate); the subunit is never compiled");
                     end if;
                  end;
               end if;
            end;
         end loop;
         if Found < Floor then
            Report ("Check_Orphan_Subunits found" & Natural'Image (Found) & " subunits under " & Tree
                    & ", fewer than" & Natural'Image (Floor) & "; the scan is broken");
         end if;
      end Check_Tree;
   begin
      Require_Tells_Apart
        ("Check_Orphan_Subunits", "sample", Samples, Orphaned'Access,
         Flagged_Is => "a subunit its parent has no stub for", Quiet_Is => "a subunit with its stub");
      Check_Tree (Root & "/src", Floor => 300);
      Check_Tree (Root & "/tests/tests/src", Floor => 500);
      Check_Tree (Root & "/tools/src", Floor => 50);
   end Check_Orphan_Subunits;
