with Files.Resources;
with Project_Tools.Files;
separate (Files_Suite.Startup)
   procedure Test_Localization_Error_And_Command_Keys (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Error_Keys : Files.Types.String_Vectors.Vector;
      Western_Locales : constant Files.Types.String_Vectors.Vector :=
        [To_Unbounded_String ("da-DK"), To_Unbounded_String ("de-DE"), To_Unbounded_String ("es-ES"),
         To_Unbounded_String ("fr-FR"), To_Unbounded_String ("it-IT"), To_Unbounded_String ("nl-NL"),
         To_Unbounded_String ("pt-PT"), To_Unbounded_String ("sv-SE"), To_Unbounded_String ("nb-NO"),
         To_Unbounded_String ("fi-FI")];

      procedure Add_Error_Key (Key : String) is
      begin
         Error_Keys.Append (To_Unbounded_String (Key));
      end Add_Error_Key;
   begin
      --  Every error message the catalog holds, read from the catalog itself
      --  (check_all's Check_Error_Keys_Used holds each to a use in src/),
      --  and the notices said on the error line beside them.
      declare
         Catalog : constant String :=
           Project_Tools.Files.Read_Raw_File (Files.Resources.Share_Path ("files.catalog"));
         First   : Positive := Catalog'First;
         Last    : Natural;
      begin
         while First <= Catalog'Last loop
            Last := First;
            while Last <= Catalog'Last and then Catalog (Last) /= ASCII.LF loop
               Last := Last + 1;
            end loop;
            declare
               Line      : constant String := Catalog (First .. Last - 1);
               Separator : constant Natural := Ada.Strings.Fixed.Index (Line, " = ");
            begin
               if Line'Length > 9 and then Line (Line'First .. Line'First + 8) = "en.error." and then Separator > 0
               then
                  Add_Error_Key (Line (Line'First + 3 .. Separator - 1));
               end if;
            end;
            First := Last + 1;
         end loop;
      end;
      Assert (Natural (Error_Keys.Length) >= 50,
              "the catalog's error keys are read:" & Error_Keys.Length'Image);
      Assert (Error_Keys.Contains (To_Unbounded_String ("error.io.no_space")),
              "the catalog's error keys include error.io.no_space");
      Add_Error_Key ("search.no_matches");
      Add_Error_Key ("search.truncated");
      Add_Error_Key ("search.incomplete");
      Add_Error_Key ("undo.unavailable");
      Add_Error_Key ("undo.partial");
      for Key of Error_Keys loop
         declare
            Text_Key : constant String := To_String (Key);
         begin
            --  A message naming a path is formatted with one.
            Assert
              ((if Text_Key = Files.File_System.Rename_Stranded_Key or else Text_Key = "error.extract.entry_refused"
                 or else Text_Key in "error.connect_server" | "error.join.unreadable" | "error.pages.none"
                then Files.Localization.Text (Text_Key, "path", "/left/here") /= Text_Key
                else Files.Localization.Text (Text_Key) /= Text_Key),
               "error localization exists for " & Text_Key);
         end;
      end loop;
      --  Why an operation failed is shown in every locale that translates
      --  the generic failure it replaces.
      for Key of Error_Keys loop
         declare
            Text_Key : constant String := To_String (Key);
         begin
            if Text_Key'Length > 9 and then Text_Key (Text_Key'First .. Text_Key'First + 8) = "error.io." then
               for Locale of Western_Locales loop
                  Assert
                    (Files.Localization.Text (Text_Key, To_String (Locale)) /= Files.Localization.Text (Text_Key),
                     To_String (Locale) & " translates " & Text_Key);
               end loop;
            end if;
         end;
      end loop;
      for Id in Files.Commands.Registered_Command_Id loop
         declare
            Name_Key        : constant String := Files.Commands.Name_Key (Id);
            Description_Key : constant String := Files.Commands.Description_Key (Id);
         begin
            Assert (Name_Key /= "", "registered command has a localization name key");
            Assert
              (Files.Localization.Text (Name_Key) /= Name_Key,
               "registered command name is localized for " & Files.Commands.Identifier (Id));
            if Description_Key /= "" then
               Assert
                 (Files.Localization.Text (Description_Key) /= Description_Key,
                  "registered command description is localized for " & Files.Commands.Identifier (Id));
            end if;
         end;
      end loop;
   end Test_Localization_Error_And_Command_Keys;
