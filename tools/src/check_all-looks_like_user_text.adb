separate (Check_All)
   function Looks_Like_User_Text (Literal : String) return Boolean is
      Has_Letter : Boolean := False;
      Has_Space  : Boolean := False;
   begin
      --  Shell/command fragments and similar code carry metacharacters that
      --  never appear in user-visible prose; they are not localizable text.
      for Char of Literal loop
         if Char in '$' | ';' | '|' | '<' | '>' then
            return False;
         end if;
      end loop;

      --  An absolute filesystem path is not prose. Font files force the point:
      --  "/System/Library/Fonts/Apple Color Emoji.ttc" is a name Apple chose,
      --  spaces and capitals and all, and there is nothing in it to translate.
      if Literal'Length > 1 and then Literal (Literal'First) = '/' then
         return False;
      end if;

      --  Shell verbs assembled into the terminal command line. They carry no
      --  metacharacter of their own -- "cd /d " is cmd's change-directory form,
      --  "cd " every POSIX shell's -- but they are shell syntax, not localizable
      --  user text.
      if Literal = "cd /d "
        or else Literal = "cd "
      then
         return False;
      end if;

      if Literal = "untitled "
        or else Literal = "untitled.txt"
        or else Literal = "[Trash Info]"
        or else Literal = "Path="
        or else Literal = "DeletionDate="
      then
         return False;
      end if;

      --  A PDF's syntax as Files.Printing writes it, and the words lpstat
      --  names the default printer by in the C locale, which it reads.
      if Literal in " 0 obj" | "q " | " 0 0 cm /P Do Q" | " 00000 n " | " 0 R " | "0000000000 65535 f "
                  | "system default destination: "
      then
         return False;
      end if;

      --  The Markdown document Files.Extracting writes, whose title and name
      --  are the same whatever the locale, and a PDF's operator by which
      --  Files.Text_Extraction tells a page's code.
      if Literal in "# Extracted text" | "Extracted text.md" | "Folder comparison.md" | " Tf" | " size=" then
         return False;
      end if;

      --  A smoke run's result marker, the line CI greps for whatever the
      --  locale ("runtime-smoke: PASS"): a protocol word, never prose.
      for Marker of String_List'[To_Unbounded_String ("runtime-smoke:"), To_Unbounded_String ("live-smoke:")] loop
         declare
            Head : constant String := To_String (Marker);
         begin
            if Literal'Length >= Head'Length
              and then Literal (Literal'First .. Literal'First + Head'Length - 1) = Head
              and then Literal (Literal'First + Head'Length .. Literal'Last) in "" | " " | " PASS" | " FAIL"
            then
               return False;
            end if;
         end;
      end loop;

      --  A settings-file key with its separator ("sort_field = ", or
      --  "label" & " = " joined): an identifier is the format's, not prose.
      if Literal'Length > 3
        and then Literal (Literal'Last - 2 .. Literal'Last) = " = "
        and then (for all Char of Literal (Literal'First .. Literal'Last - 3) =>
                    Char in 'a' .. 'z' | '0' .. '9' | '_')
      then
         return False;
      end if;

      for Char of Literal loop
         if (Char >= 'A' and then Char <= 'Z') or else (Char >= 'a' and then Char <= 'z') then
            Has_Letter := True;
         elsif Char = ' ' then
            Has_Space := True;
         end if;
      end loop;

      return Has_Letter and then Has_Space;
   end Looks_Like_User_Text;
