separate (Check_All)
   procedure Check_Rendering_Architecture is
      Rendering_Body : constant String := Root & "/src/files-rendering.adb";
      Rendering_Spec : constant String := Root & "/src/files-rendering.ads";
      Hit_Body       : constant String := Root & "/src/files-rendering-hit.adb";
      Layouts_Spec   : constant String := Root & "/src/files-rendering-layouts.ads";
      Text_Spec      : constant String := Root & "/src/files-rendering-text.ads";
      Fonts_Body     : constant String := Root & "/src/files-fonts.adb";
      Fonts_Spec     : constant String := Root & "/src/files-fonts.ads";
      Application_Body : constant String := Root & "/src/files-application.adb";
      Windows_Body   : constant String := Root & "/src/files-application-windows.adb";
      Tests          : constant String := Combined_Suite;

      procedure Check_Rendering_Sources is separate;
   begin
      --  Rendering reads the file system's types and two capability queries;
      --  every call that lists, writes or validates is someone else's.
      Require_Only_Names_From
        ("files-rendering",
         "Files.File_System",
         [To_Unbounded_String ("Directory_Item"),
          To_Unbounded_String ("Item_Vectors"),
          To_Unbounded_String ("Permissions"),
          To_Unbounded_String ("Drop_Move"),
          To_Unbounded_String ("Drop_Import_Mode"),
          To_Unbounded_String ("Directory_Size_Result")],
         "rendering must not list, write or validate files");
      --  Of the paths the settings keep, only what they say: no favorite,
      --  recent or label is changed while a frame is drawn.
      Require_Only_Names_From
        ("files-rendering",
         "Files.Settings.Path_References",
         [To_Unbounded_String ("Index_Paths"),
          To_Unbounded_String ("Path_Index"),
          To_Unbounded_String ("Is_Favorite"),
          To_Unbounded_String ("Label_Of"),
          To_Unbounded_String ("Note_Of"),
          To_Unbounded_String ("Recent_Paths")],
         "rendering must not change favorites, recents or labels");
      --  Of permissions and ownership, only whether the host supports them.
      Require_Only_Names_From
        ("files-rendering",
         "Files.File_System.Permissions",
         [To_Unbounded_String ("Supports_Permissions"),
          To_Unbounded_String ("Supports_Ownership")],
         "rendering must not change permissions or ownership");
      Check_Rendering_Sources;

      --  Lock the Files.* import boundary of the rendering layer through the
      --  shared helper. The allow-lists are the units each source actually
      --  imports today, so the operations, controller, and application-startup
      --  units (and any other new Files.* dependency) are rejected.
      Require_Only_Allowed_With_Clauses
        (Rendering_Spec,
         "Files.",
         [To_Unbounded_String ("Files.Breadcrumbs"),
          To_Unbounded_String ("Files.Commands"),
          To_Unbounded_String ("Files.Folder_Tree"),
          To_Unbounded_String ("Files.File_Types"),
          To_Unbounded_String ("Files.Icon_Themes"),
          --  The item an info-pane row carries whole, and its folder size.
          To_Unbounded_String ("Files.Items"),
          To_Unbounded_String ("Files.File_System_Types"),
          To_Unbounded_String ("Files.Model"),
          To_Unbounded_String ("Files.Preference_Types"),
          To_Unbounded_String ("Files.Media_Facts"),
          To_Unbounded_String ("Files.Folder_Differences"),
          To_Unbounded_String ("Files.Prompts"),
          To_Unbounded_String ("Files.Print_Types"),
          To_Unbounded_String ("Files.Sound_Types"),
          To_Unbounded_String ("Files.Quick_Look"),
          --  What is chosen in the search bar, and which of its menus is open.
          To_Unbounded_String ("Files.Filter_Terms"),
          To_Unbounded_String ("Files.Search_Bar"),
          To_Unbounded_String ("Files.Settings"),
          To_Unbounded_String ("Files.Types"),
          To_Unbounded_String ("Files.UI_Types")]);
      Require_Only_Allowed_With_Clauses
        (Rendering_Body,
         "Files.",
         [To_Unbounded_String ("Files.Rendering.Display_Text"),
          To_Unbounded_String ("Files.File_System"),
          To_Unbounded_String ("Files.File_Types"),
          To_Unbounded_String ("Files.Fonts"),
          To_Unbounded_String ("Files.Localization"),
          To_Unbounded_String ("Files.Rendering.Geometry"),
          To_Unbounded_String ("Files.Rendering.Labels"),
          To_Unbounded_String ("Files.Rendering.Layouts")]);
      --  Hit-testing stays pure geometry: it may import only the rendering
      --  layer's own geometry (the body is also covered above as a
      --  files-rendering-* source).
      Require_Only_Allowed_With_Clauses
        (Hit_Body,
         "Files.",
         --  The view mode and detail columns it tests against: value types;
         --  and which rows a context menu has, which its hit test walks.
         [To_Unbounded_String ("Files.Commands.Context_Menus"),
          To_Unbounded_String ("Files.Preference_Types"),
          To_Unbounded_String ("Files.Rendering.Geometry")]);
      --  The layouts and the text read no model and no files: snapshots in,
      --  geometry or glyphs out.
      Require_Only_Allowed_With_Clauses
        (Layouts_Spec,
         "Files.",
         [To_Unbounded_String ("Files.Commands"),
          To_Unbounded_String ("Files.Preference_Types"),
          To_Unbounded_String ("Files.Types"),
          To_Unbounded_String ("Files.UI_Types")]);
      Require_Only_Allowed_With_Clauses
        (Text_Spec,
         "Files.",
         No_Units);

      --  A subunit inherits its parent's context and may add with clauses
      --  of its own, which the two lists above would not see. Every
      --  files-rendering-* body is held to the union of the two, plus the
      --  units the snapshot and frame subunits import for themselves.
      declare
         Stateful_Overlay_Units : constant Project_Tools.Ada_Source.String_List :=
           [To_Unbounded_String ("Guikit.Command_Palette"),
            To_Unbounded_String ("Guikit.Settings_Panel")];
         Family_Allowed : constant Project_Tools.Ada_Source.String_List :=
           [To_Unbounded_String ("Files.Breadcrumbs"),
            To_Unbounded_String ("Files.Commands"),
            To_Unbounded_String ("Files.Commands.Context_Menus"),
            To_Unbounded_String ("Files.Commands.Status"),
            --  The text's rendering mode, read once per process.
            To_Unbounded_String ("Files.Environment"),
            To_Unbounded_String ("Files.Extension_Labels"),
            To_Unbounded_String ("Files.Extra_Info"),
            To_Unbounded_String ("Files.File_System"),
            To_Unbounded_String ("Files.File_System.Permissions"),
            --  The filesystem layer's value types alone (volume space, the
            --  account kind), no I/O.
            To_Unbounded_String ("Files.File_System_Types"),
            To_Unbounded_String ("Files.File_Types"),
            To_Unbounded_String ("Files.Folder_Tree"),
            To_Unbounded_String ("Files.Icon_Themes"),
            To_Unbounded_String ("Files.Fonts"),
            To_Unbounded_String ("Files.Grouping"),
            To_Unbounded_String ("Files.Items"),
            To_Unbounded_String ("Files.Localization"),
            To_Unbounded_String ("Files.Model"),
            To_Unbounded_String ("Files.Model.Clipboard"),
            To_Unbounded_String ("Files.Model.Context_Menu"),
            To_Unbounded_String ("Files.Model.Creation"),
            --  Which folders are open in place, read for the rows.
            To_Unbounded_String ("Files.Model.Expansion"),
            To_Unbounded_String ("Files.Model.Filtering"),
            To_Unbounded_String ("Files.Model.Folder_Sizes"),
            To_Unbounded_String ("Files.Model.Field_Selection"),
            To_Unbounded_String ("Files.Model.Listing_Totals"),
            To_Unbounded_String ("Files.Model.Media_Details"),
            To_Unbounded_String ("Files.Model.Settings_Pane"),
            To_Unbounded_String ("Files.Model.Info_Pane"),
            --  The foreground progress the info pane and dialog show, read.
            To_Unbounded_String ("Files.Model.Jobs"),
            To_Unbounded_String ("Files.Model.Label_Picker"),
            To_Unbounded_String ("Files.Model.Ownership_Input"),
            To_Unbounded_String ("Files.Model.Pasting"),
            To_Unbounded_String ("Files.Model.Handover"),
            To_Unbounded_String ("Files.Model.Printing"),
            To_Unbounded_String ("Files.Model.Playback"),
            To_Unbounded_String ("Files.Model.Quick_Look"),
            To_Unbounded_String ("Files.Model.Recent"),
            To_Unbounded_String ("Files.Model.Rename"),
            To_Unbounded_String ("Files.Model.Root_Selector"),
            To_Unbounded_String ("Files.Model.Selection"),
            To_Unbounded_String ("Files.Model.Search_Bar"),
            To_Unbounded_String ("Files.Model.Sort_Menu"),
            To_Unbounded_String ("Files.Model.Status_Samples"),
            To_Unbounded_String ("Files.Model.Tree_Panel"),
            To_Unbounded_String ("Files.Preference_Types"),
            To_Unbounded_String ("Files.Media_Facts"),
            To_Unbounded_String ("Files.Folder_Differences"),
            To_Unbounded_String ("Files.Prompts"),
            To_Unbounded_String ("Files.Print_Types"),
            To_Unbounded_String ("Files.Sound_Types"),
            To_Unbounded_String ("Files.Quick_Look"),
            --  What the search bar offers and what is chosen in it: values.
            To_Unbounded_String ("Files.Search_Bar"),
            To_Unbounded_String ("Files.Filter_Terms"),
            To_Unbounded_String ("Files.Label_Names"),
            To_Unbounded_String ("Files.Rendering.Display_Text"),
            To_Unbounded_String ("Files.Rendering.Geometry"),
            To_Unbounded_String ("Files.Rendering.Glyph_Pictures"),
            To_Unbounded_String ("Files.Rendering.Labels"),
            To_Unbounded_String ("Files.Rendering.Layouts"),
            To_Unbounded_String ("Files.Rendering.Layouts.Details"),
            To_Unbounded_String ("Files.Rendering.Layouts.Dialogs"),
            To_Unbounded_String ("Files.Rendering.Layouts.Menus"),
            To_Unbounded_String ("Files.Rendering.Layouts.Search_Bar"),
            To_Unbounded_String ("Files.Rendering.Layouts.Tabs"),
            To_Unbounded_String ("Files.Rendering.Layouts.Tree"),
            To_Unbounded_String ("Files.Rendering.Overlay_Glyphs"),
            To_Unbounded_String ("Files.Root_Labels"),
            To_Unbounded_String ("Files.Settings"),
            To_Unbounded_String ("Files.Settings.Path_References"),
            --  Text helpers (a leaf name's parts, case folding), no I/O.
            To_Unbounded_String ("Files.Name_Parts"),
            To_Unbounded_String ("Files.Text_Basics"),
            To_Unbounded_String ("Files.Text_Case"),
            To_Unbounded_String ("Files.Calendar_Days"),
            To_Unbounded_String ("Files.Timing"),
            To_Unbounded_String ("Files.Types"),
            To_Unbounded_String ("Files.UI_Types")];
      begin
         for Item of Src_Files ("files-rendering-*.ad?", "Check_Rendering_Architecture") loop
            Require_Only_Allowed_With_Clauses (To_String (Item), "Files.", Family_Allowed);
            --  The stateful overlays render at the window layer (CLAUDE.md):
            --  their state cannot pass through the immutable snapshot.
            for Unit of Stateful_Overlay_Units loop
               Require_Only_Allowed_With_Clauses (To_String (Item), To_String (Unit), No_Units);
            end loop;
            for Unit of Filesystem_Units loop
               Require_Only_Allowed_With_Clauses (To_String (Item), To_String (Unit), No_Units);
            end loop;
         end loop;
         --  The parent's own spec and body too: the text checks above match
         --  one spelling of a with clause, this one parses them.
         for Suffix in 1 .. 2 loop
            for Unit of Filesystem_Units loop
               Require_Only_Allowed_With_Clauses
                 (Root & "/src/files-rendering.ad" & (if Suffix = 1 then "s" else "b"), To_String (Unit), No_Units);
            end loop;
            for Unit of Stateful_Overlay_Units loop
               Require_Only_Allowed_With_Clauses
                 (Root & "/src/files-rendering.ad" & (if Suffix = 1 then "s" else "b"), To_String (Unit), No_Units);
            end loop;
         end loop;
      end;

      --  As tokens, so a guard holds however the code is laid out. (Whether
      --  font discovery offers a TTC collection, which the text renderer
      --  cannot initialize, is a behaviour: Test_Text_Glyph_Rasterization.)
      Require_None
        ([Banned
           (Unit_Tokens, Fonts_Body, "Textrender.Reset",
            "font discovery must not reset process-global text renderer state"),
         Banned
           (Unit_Tokens, Fonts_Body, "Textrender.Load_Font",
            "font discovery must not load fonts through the live text renderer"),
         Banned
           (Unit_Tokens, Fonts_Body, "Textrender.Get_Glyph",
            "font discovery must not probe glyphs through the live text renderer"),
         Banned
           (Unit_Tokens, Fonts_Body, "use Textrender",
            "font discovery must name Textrender's operations in full, so the guards above see them"),
         Banned
           (Unit_Tokens, Fonts_Body, "function Is_Required_Zero_Width_Codepoint",
            "font discovery must not keep a local required zero-width glyph classifier"),
         Banned
           (Unit_Tokens, Windows_Body, "Glyphs.Missing_Glyph_Count >",
            "live rendering must not reload fonts during every frame with missing glyphs"),
         Banned
           (Unit_Literal, Rendering_Body, "/usr/share/fonts",
            "rendering body must not hard-code system font paths"),
         Banned
           (Unit_Tokens, Rendering_Body, "Add_Border (X, Y, Draw_Size, Draw_Size,",
            "main-section icon assets must not draw an extra outer square border"),
         Banned
           (Unit_Tokens, Rendering_Body, "procedure Add_Pixel_Icon",
            "toolbar icon rendering must not use enlarged 7x7 pixel glyphs"),
         Banned
           (Unit_Tokens, Rendering_Body, "Item_State_Inset",
            "main-view hover and selection blocks must include the item padding area"),
         Banned
           (Unit_Tokens, Rendering_Body, "& ""...""",
            "rendering fitted text must not append three ASCII dots"),
         Banned
           (Unit_Tokens, Rendering_Body, "function Is_Required_Zero_Width_Codepoint",
            "text glyph rendering must not keep a local required zero-width glyph classifier"),
         Banned
           (Unit_Tokens, Rendering_Body, "procedure Decode_Next_Codepoint",
            "text glyph rendering must not keep a local UTF-8 decoder"),
         Banned
           (Unit_Tokens, Rendering_Body, "Unit_Width - 1",
            "text glyph rendering must not half-shift wide Unicode filename glyphs")]);

      --  The biggest bodies may shrink but not grow (CLAUDE.md: keep
      --  files-rendering.adb from regrowing): a new large subprogram goes
      --  into a subunit of its own. Lower a ceiling when a file shrinks.
      --  The ceiling is the ratchet (Target_Lines); the byte cap is what
      --  that many lines of at most 120 characters can hold, so the line
      --  count decides.
      declare
         procedure Require_At_Most (Name : String; Lines : Positive) is
            Errors : Natural := 0;
         begin
            Project_Tools.Source_Budgets.Check_Line_Byte_Budget
              (Errors             => Errors,
               Root               => Root,
               Relative_Path      => "src/" & Name,
               Label              => Name & " (move new code into a subunit)",
               Target_Lines       => Lines,
               Max_Lines          => Lines + 1,
               Min_Headroom_Lines => 1,
               Max_Bytes          => (Lines + 1) * 121);
            Count_Problems (Errors);
         end Require_At_Most;
      begin
         Require_At_Most ("files-rendering.adb", 133);
         Require_At_Most ("files-rendering-layouts.adb", 407);
         Require_At_Most ("files-rendering-geometry.adb", 584);
         Require_At_Most ("files-rendering-build_frame_commands.adb", 671);
         Require_At_Most ("files-application-windows.adb", 1_000);
      end;
   end Check_Rendering_Architecture;
