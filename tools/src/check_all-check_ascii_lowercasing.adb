separate (Check_All)
   procedure Check_Ascii_Lowercasing is
      --  Ada.Characters.Handling's To_Lower and To_Upper map Latin-1 bytes,
      --  so on UTF-8 they corrupt a lead byte (0xC3 "Ä" becomes 0xE3). src
      --  case-maps with Files.Text_Case.To_Lower_Ascii / To_Upper_Ascii or folds
      --  with Fold_Case. Read as tokens, so a call split over lines, a use
      --  clause with a bare name, or a renaming of the package are all seen;
      --  Ada.Wide_Wide_Characters.Handling (full Unicode) stays allowed.

      --  Ada.Strings.Maps.Constants' Lower_Case_Map and Upper_Case_Map and
      --  GNAT.Case_Util's To_Lower, To_Upper and To_Mixed map the same
      --  Latin-1 bytes, and are refused as well.

      use type Tokens.Token_Kind;

      --  Each case-mapping of Text that maps Latin-1 bytes, passed to Found
      --  with its line and what it is.
      procedure Scan
        (Text  : String;
         Found : not null access procedure (Line : Positive; What : String))
      is
         Toks : constant Tokens.Token_List := Tokens.Tokens_Of (Text);
         Last : constant Natural := Toks.Last_Index;

         function Dot_At (Index : Integer) return Boolean is (Symbol_At (Toks, Index, "."));

         --  "handling" at Index names Ada.Characters.Handling: written bare
         --  (after "use Ada.Characters") or after "characters.", never after
         --  "wide_characters." or "wide_wide_characters.".
         function Narrow_Handling_At (Index : Positive) return Boolean is
           (Word_At (Toks, Index, "handling")
            and then (not Dot_At (Index - 1) or else Word_At (Toks, Index - 2, "characters")));

         procedure Flag (Index : Positive; What : String) is
         begin
            Found (Toks (Index).Line, What);
         end Flag;

         --  "case_util" at Index names GNAT.Case_Util.
         function Case_Util_At (Index : Positive) return Boolean is (Word_At (Toks, Index, "case_util"));

         function Case_Util_Call (Index : Positive) return Boolean is
           (Word_At (Toks, Index, "to_lower") or else Word_At (Toks, Index, "to_upper")
            or else Word_At (Toks, Index, "to_mixed"));

         Uses_Handling  : Boolean := False;
         Uses_Case_Util : Boolean := False;
      begin
         for Index in 1 .. Last loop
            --  A name through the package: [Ada.][Characters.]Handling.To_Lower.
            if Narrow_Handling_At (Index)
              and then Dot_At (Index + 1)
              and then (Word_At (Toks, Index + 2, "to_lower") or else Word_At (Toks, Index + 2, "to_upper"))
            then
               Flag (Index, "Ada.Characters.Handling." & To_String (Toks (Index + 2).Text));
            end if;

            --  "use [Ada.][Characters.]Handling" (not "use type"): every bare
            --  To_Lower / To_Upper below may then be the Latin-1 one.
            if Word_At (Toks, Index, "use") and then not Word_At (Toks, Index + 1, "type")
              and then not Word_At (Toks, Index + 1, "all")
            then
               declare
                  Name_Last : constant Positive :=
                    (if Index < Last then Tokens.Past_Name_Prefix (Toks, Index + 1) else Index);
               begin
                  if Name_Last > Index and then Narrow_Handling_At (Name_Last) then
                     Uses_Handling := True;
                     Flag (Index, "a use clause for Ada.Characters.Handling");
                  end if;
               end;
            end if;

            --  The Latin-1 case maps of Ada.Strings.Maps.Constants, by any
            --  prefix but the wide packages' own.
            if (Word_At (Toks, Index, "lower_case_map") or else Word_At (Toks, Index, "upper_case_map"))
              and then not (Dot_At (Index - 1)
                            and then (Word_At (Toks, Index - 2, "wide_constants")
                                      or else Word_At (Toks, Index - 2, "wide_wide_constants")))
            then
               Flag (Index, "Ada.Strings.Maps.Constants." & To_String (Toks (Index).Text));
            end if;

            --  GNAT.Case_Util's mappings, qualified, and a use of it.
            if Case_Util_At (Index) and then Dot_At (Index + 1) and then Case_Util_Call (Index + 2) then
               Flag (Index, "GNAT.Case_Util." & To_String (Toks (Index + 2).Text));
            end if;
            if Word_At (Toks, Index, "use") and then not Word_At (Toks, Index + 1, "type")
              and then not Word_At (Toks, Index + 1, "all") and then Index < Last
            then
               declare
                  Name_Last : constant Positive := Tokens.Past_Name_Prefix (Toks, Index + 1);
               begin
                  if Name_Last > Index and then Case_Util_At (Name_Last) then
                     Uses_Case_Util := True;
                     Flag (Index, "a use clause for GNAT.Case_Util");
                  end if;
               end;
            end if;

            --  "renames Ada.Characters[.Handling]": a second name for the
            --  package would hide the calls from the rule above.
            if Word_At (Toks, Index, "renames")
              and then Word_At (Toks, Index + 1, "ada") and then Dot_At (Index + 2)
              and then Word_At (Toks, Index + 3, "characters")
              and then (Symbol_At (Toks, Index + 4, ";")
                        or else (Dot_At (Index + 4) and then Word_At (Toks, Index + 5, "handling")
                                 and then Symbol_At (Toks, Index + 6, ";")))
            then
               Flag (Index, "a renaming of Ada.Characters or Ada.Characters.Handling");
            end if;
         end loop;

         if Uses_Handling or else Uses_Case_Util then
            for Index in 1 .. Last loop
               if (Word_At (Toks, Index, "to_lower") or else Word_At (Toks, Index, "to_upper")
                   or else (Uses_Case_Util and then Word_At (Toks, Index, "to_mixed")))
                 and then not Dot_At (Index - 1)
                 and then Toks (Index).Kind = Tokens.Word
               then
                  Flag (Index, "a bare " & To_String (Toks (Index).Text) & " under a use of "
                        & (if Uses_Handling then "Ada.Characters.Handling" else "GNAT.Case_Util"));
               end if;
            end loop;
         end if;
      end Scan;

      procedure Check_File (Path : String) is
         procedure Found (Line : Positive; What : String) is
         begin
            Report
              (Path & ":" & Ada.Strings.Fixed.Trim (Positive'Image (Line), Ada.Strings.Left)
               & ": " & What & " -- it case-maps Latin-1 bytes and corrupts UTF-8; use "
               & "Files.Text_Case.To_Lower_Ascii / To_Upper_Ascii, or Fold_Case for text a person reads");
         end Found;
      begin
         Scan (To_String (Project_Tools.Text.Read_Text_File (Path)), Found'Access);
      end Check_File;

      function Flags (Text : String) return Boolean is
         Any : Boolean := False;

         procedure Found (Line : Positive; What : String) is
            pragma Unreferenced (Line, What);
         begin
            Any := True;
         end Found;
      begin
         Scan (Text, Found'Access);
         return Any;
      end Flags;

      Samples : constant Guard_Sample_List :=
        [Sample ("X := Ada.Characters.Handling.To_Lower (Name);", Flagged => True),
         Sample ("X := Characters.Handling.To_Upper (Name);", Flagged => True),
         Sample ("use Ada.Characters.Handling;" & ASCII.LF & "X := To_Lower (Name);", Flagged => True),
         Sample ("package H renames Ada.Characters.Handling;", Flagged => True),
         Sample ("X := Translate (Name, Ada.Strings.Maps.Constants.Lower_Case_Map);", Flagged => True),
         Sample ("X := Translate (Name, Upper_Case_Map);", Flagged => True),
         Sample ("GNAT.Case_Util.To_Lower (Name);", Flagged => True),
         Sample ("use GNAT.Case_Util;" & ASCII.LF & "To_Mixed (Name);", Flagged => True),
         Sample ("X := Files.Text_Case.To_Lower_Ascii (Name);" & ASCII.LF
                 & "Y := Ada.Wide_Wide_Characters.Handling.To_Lower (W);", Flagged => False),
         Sample ("X := Translate (W, Ada.Strings.Wide_Maps.Wide_Constants.Lower_Case_Map);", Flagged => False),
         Sample ("X := Files.Text_Case.Fold_Case (Name);", Flagged => False)];
   begin
      Require_Tells_Apart
        ("Check_Ascii_Lowercasing", "sample", Samples, Flags'Access,
         Flagged_Is => "a Latin-1 case mapping", Quiet_Is => "a UTF-8-safe one");
      For_Each_Ada_Source (Root & "/src", Check_File'Access);
   end Check_Ascii_Lowercasing;
