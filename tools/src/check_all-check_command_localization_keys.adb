separate (Check_All)
   procedure Check_Command_Localization_Keys is
      use Tokens;

      --  The command catalog's body and its subunits: a literal key moved
      --  into a subunit is still checked.
      Units : constant String := "files-commands";

      --  Each command key Text writes as a literal, handed to Visit.
      procedure For_Each_Key (Text : String; Visit : not null access procedure (Key : String)) is
      begin
         for Item of Tokens_Of (Text, Preserve_Case => True) loop
            if Item.Kind = Literal and then not Item.Is_Character
              and then Starts_With (To_String (Item.Text), "command.")
            then
               Visit (To_String (Item.Text));
            end if;
         end loop;
      end For_Each_Key;

      function Names_A_Key (Text : String) return Boolean is
         Found : Boolean := False;

         procedure Note (Key : String) is
            pragma Unreferenced (Key);
         begin
            Found := True;
         end Note;
      begin
         For_Each_Key (Text, Note'Access);
         return Found;
      end Names_A_Key;

      --  What the guard must tell apart, checked before any source.
      Samples : constant Guard_Sample_List :=
        [Sample ("return ""command.open.name"";", Flagged => True),
         Sample ("Key => ""command.sort.size"",", Flagged => True),
         Sample ("--  ""command.in.a.comment""" & ASCII.LF & "return ""settings.save"";", Flagged => False),
         Sample ("return ""command"" & '.' & Name;", Flagged => False)];

      Seen : Natural := 0;
   begin
      Require_Tells_Apart
        ("Check_Command_Localization_Keys", "sample", Samples, Names_A_Key'Access,
         Flagged_Is => "a literal command key", Quiet_Is => "no command key");
      for Item of Src_Files (Units & "*.adb", "Check_Command_Localization_Keys") loop
         declare
            Path : constant String := To_String (Item);
            Text : constant String := Src_Text (Path);
         begin
            --  The catalog's own body, or a subunit of it -- not a child unit,
            --  whose keys are its own concern.
            if Ada.Directories.Simple_Name (Path) = Units & ".adb"
              or else Ada.Strings.Fixed.Index (Text, "separate (Files.Commands)") > 0
            then
               declare
                  procedure Require (Key : String) is
                  begin
                     Seen := Seen + 1;
                     Require_Catalog_Key (Path, Key);
                  end Require;
               begin
                  For_Each_Key (Text, Require'Access);
               end;
            end if;
         end;
      end loop;
      --  The catalog names five command keys of its own today; fewer means
      --  the scan lost them, not that they went away.
      if Seen < 5 then
         Report ("check_all's Check_Command_Localization_Keys found" & Natural'Image (Seen)
                 & " literal command keys in Files.Commands, fewer than 5: the scan is broken");
      end if;
   end Check_Command_Localization_Keys;
