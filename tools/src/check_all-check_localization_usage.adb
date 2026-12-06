separate (Check_All)
   procedure Check_Localization_Usage is
      --  Where the process's locale is worked out (Files.Localization.Locales).
      Localization  : constant String := Root & "/src/files-localization-locales.adb";
      Check_Source  : constant String := Combined_Check_All;

      --  The catalogs' own units hold locale names and modifiers (latin,
      --  cyrillic), no user text: Files.Localization's body is skipped by
      --  For_Each_Ada_Source, its Locales child here.
      procedure Check_Outside_Locales (Path : String) is
      begin
         if Ada.Directories.Simple_Name (Path) /= "files-localization-locales.adb" then
            Check_No_User_Text_Literals (Path);
         end if;
      end Check_Outside_Locales;
   begin
      --  The i18n dependency and its pin are Check_Crate_Structure's.
      Require_In_Text
        (Check_Source,
         "if Literal = ""cd /d """ & ASCII.LF
         & "        or else Literal = ""cd """,
         "hard-coded text checks must keep terminal shell-verb exemptions narrow");
      Require_Contains
        (Check_Source,
         "function Diagnostic_Pragma_Length",
         "hard-coded text checks must exempt developer-diagnostic pragma messages");
      Require_Contains
        (Root & "/tools/src/check_all-scan_user_text.adb",
         "Diagnostic_Pragma_Length (",
         "hard-coded text checks must exempt developer-diagnostic pragma messages");
      Require_In_Text
        (Check_Source,
         "if Literal = ""untitled """,
         "hard-coded text checks must keep create-file name template exemptions narrow");
      Require_In_Text
        (Check_Source,
         "or else Literal = ""untitled.txt""",
         "hard-coded text checks must keep default create-file name exemptions narrow");
      Require_In_Text
        (Check_Source,
         "or else Literal = ""[Trash Info]""" & ASCII.LF
         & "        or else Literal = ""Path=""" & ASCII.LF
         & "        or else Literal = ""DeletionDate=""",
         "hard-coded text checks must keep trashinfo metadata exemptions narrow");
      --  A settings key is exempt only as one lower-case identifier before
      --  " = ": no phrase is ever one word.
      Require_In_Text
        (Check_Source,
         "and then (for all Char of Literal (Literal'First .. Literal'Last - 3) =>" & ASCII.LF
         & "                    Char in 'a' .. 'z' | '0' .. '9' | '_')",
         "hard-coded text checks must keep settings syntax exemptions narrow");
      Require_In_Text
        (Check_Source,
         "and then Key /= ""settings.conf""" & ASCII.LF
         & "        and then not Contains (Key, ""|"")",
         "indirect localization key checks must ignore settings filenames");
      Require_In_Text
        (Check_Source,
         "and then not Contains (Key, ""|"")",
         "indirect localization key checks must ignore structured metadata tokens");
      Require_In_Text
        (Check_Source,
         "Except => ""files-commands.adb""",
         "indirect localization key checks must not treat stable command identifiers as catalog keys");

      Check_User_Text_Samples;
      For_Each_Ada_Source (Root & "/src", Check_Outside_Locales'Access, Except => "files-localization.adb");
      Check_Catalog_Unique_Keys;
      Check_Catalog_Format;
      Check_Catalog_Baseline_Keys;
      Check_Error_Keys_Used;
      Require_Registered_Routine
        ("Test_Localization_Runtime_Labels",
         "the test of startup, runtime-smoke and CLI help labels");
      Require_Registered_Routine
        ("Test_Startup_And_Runtime_Smoke_Reports",
         "the test of the startup and runtime smoke reports");
      Require_Registered_Routine
        ("Test_Detected_Locale_Catalogs",
         "the test of translated locale catalog loading");
      --  The per-host locale calls, and the frameworks they need, are Hostkit's
      --  now and are guarded by check_hostkit's Require_Binding (verified there
      --  by a negative test, after this comment was written while that guard did
      --  not yet exist). What has to stay true here is that
      --  files asks the host one question rather than branching per OS on its
      --  way to the environment fallbacks.
      Require_Registered_Routine
        ("Test_Host_Locale_Fallbacks",
         "the test of the environment and KDE locale fallbacks");
      Require_Contains_In_Unit
        (Localization,
         "Hostkit.Host.Native_Locale",
         "the system locale is asked of the host (Hostkit.Host.Native_Locale), not detected per OS here");
      Require_Registered_Routine
        ("Test_Localization_Pane_Labels",
         "the test of pane, status and landmark labels");
      Require_Registered_Routine
        ("Test_Localization_Error_And_Command_Keys",
         "the test of error keys and command names and descriptions");
      Check_Command_Localization_Keys;
      For_Each_Ada_Source
        (Root & "/src", Check_Indirect_Localization_Keys_In_File'Access, Except => "files-commands.adb");
      Direct_Localization_Keys := 0;
      For_Each_Ada_Source (Root & "/src", Check_Direct_Localization_Call_Keys_In_File'Access);
      if Direct_Localization_Keys < 80 then
         Report ("Check_Localization_Usage: only" & Direct_Localization_Keys'Image
                 & " literal keys handed to Files.Localization.Text or Localized were found in src/ (80 or more"
                 & " are); the direct key check is broken");
      end if;
   end Check_Localization_Usage;
